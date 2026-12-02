<?php

namespace App\Modules\Order\Services;

use App\Modules\Cart\Repositories\CartRepository;
use App\Modules\Catalog\Repositories\InventoryRepository;
use App\Modules\Order\Repositories\OrderRepository;
use App\Modules\Order\Repositories\OrderStatusHistoryRepository;
use App\Modules\Payment\Repositories\PaymentRepository;
use App\Modules\Payment\Services\VietQrService;
use App\Modules\Voucher\Services\VoucherService;
use App\Shared\Database\SqlServerRetry;
use App\Shared\Database\TechShopProcedureGateway;
use App\Shared\Exceptions\BusinessException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class CheckoutService
{
    public function __construct(
        protected OrderRepository $orderRepository,
        protected CartRepository $cartRepository,
        protected InventoryRepository $inventoryRepository,
        protected PaymentRepository $paymentRepository,
        protected OrderStatusHistoryRepository $orderStatusHistoryRepository,
        protected VietQrService $vietQrService,
        protected VoucherService $voucherService,
        protected TechShopProcedureGateway $procedureGateway
    ) {}

    /**
     * Xử lý đặt hàng (Checkout)
     *
     * @param int $userId
     * @param array $data
     * @return array
     */
    public function checkout(int $userId, array $data): array
    {
        if ($this->procedureGateway->isEnabled()) {
            $voucherCode = $data['voucher_code'] ?? null;
            $discountAmount = 0.0;

            if (!empty($voucherCode)) {
                $cart = $this->cartRepository->findActiveByUserId($userId);
                if ($cart) {
                    $previewSubtotal = $this->cartRepository->getItemsWithDetails((int) $cart->id)
                        ->sum(fn ($item) => ((float) ($item->sale_price ?? $item->price)) * (int) $item->quantity);
                    $voucher = $this->voucherService->resolve($userId, $voucherCode, (float) $previewSubtotal, false);
                    $voucherCode = $voucher['code'];
                    $discountAmount = (float) $voucher['discount_amount'];
                }
            }

            $result = $this->procedureGateway->createOrder(
                $userId,
                (string) $data['payment_method'],
                (string) $data['fullname'],
                (string) $data['phone'],
                (string) $data['address'],
                (float) ($data['shipping_fee'] ?? 0.0),
                $data['note'] ?? null,
                $voucherCode,
                $discountAmount
            );

            $orderId = (int) $result->OrderId;
            $orderNumber = (string) $result->OrderNumber;
            $totalAmount = (float) $result->TotalAmount;
            $paymentMethod = (string) $result->PaymentMethod;

            $items = $this->orderRepository->getOrderItems($orderId)->map(fn ($item) => [
                'order_id' => (string) $item->order_id,
                'variant_id' => $item->variant_id !== null ? (string) $item->variant_id : null,
                'product_name' => $item->product_name,
                'variant_name' => $item->variant_name,
                'sku' => $item->sku,
                'unit_price' => (float) $item->unit_price,
                'quantity' => (int) $item->quantity,
                'subtotal' => (float) $item->subtotal,
            ])->all();

            return [
                'order_id' => (string) $orderId,
                'order_number' => $orderNumber,
                'status' => (string) $result->OrderStatus,
                'subtotal' => (float) $result->Subtotal,
                'voucher_code' => $voucherCode,
                'discount_amount' => (float) $result->DiscountAmount,
                'shipping_fee' => (float) $result->ShippingFee,
                'total_amount' => $totalAmount,
                'payment_method' => $paymentMethod,
                'payment_expires_at' => null,
                'shipping_address' => json_decode((string) $result->ShippingAddressSnapshot, true),
                'items' => $items,
                'payment' => [
                    'id' => (string) $result->PaymentId,
                    'order_id' => (string) $orderId,
                    'method' => $paymentMethod,
                    'status' => (string) $result->PaymentStatus,
                    'amount' => $totalAmount,
                    'paid_at' => null,
                ],
                'payment_url' => null,
                'payment_instructions' => $paymentMethod === 'VietQR'
                    ? $this->vietQrService->buildInstructions($orderNumber, $totalAmount)
                    : null,
            ];
        }

        return SqlServerRetry::run(fn () => DB::transaction(function () use ($userId, $data) {
            // 1. Tìm Active Cart của user
            $cart = $this->cartRepository->findActiveByUserId($userId);
            if (!$cart) {
                throw new BusinessException('EMPTY_CART', 'Giỏ hàng của bạn đang trống', 422);
            }

            $rawItems = $this->cartRepository->getItemsWithDetails((int) $cart->id);
            if ($rawItems->isEmpty()) {
                throw new BusinessException('EMPTY_CART', 'Giỏ hàng của bạn đang trống', 422);
            }

            // 2. Sắp xếp items theo variant_id ASC để tránh deadlock khi trừ kho đồng thời
            $items = $rawItems->sortBy('variant_id')->values();

            // 3. Kiểm tra tính khả dụng và trừ kho nguyên tử
            $calculatedItems = [];
            $subtotal = 0.0;

            foreach ($items as $item) {
                // Kiểm tra trạng thái Product, Category, Variant
                if (
                    $item->product_status !== 'Active' ||
                    $item->category_status !== 'Active' ||
                    $item->variant_status !== 'Active'
                ) {
                    throw new BusinessException(
                        'ITEM_UNAVAILABLE',
                        "Sản phẩm '{$item->product_name} ({$item->variant_name})' đã ngừng kinh doanh",
                        409
                    );
                }

                $quantity = (int) $item->quantity;
                $variantId = (int) $item->variant_id;

                // Trừ tồn kho nguyên tử bằng T-SQL
                $decremented = $this->inventoryRepository->decrement($variantId, $quantity);
                if (!$decremented) {
                    throw new BusinessException(
                        'INSUFFICIENT_STOCK',
                        "Sản phẩm '{$item->product_name} ({$item->variant_name})' không đủ số lượng tồn kho",
                        409
                    );
                }

                // 4. Tính tiền từng item ở backend
                $unitPrice = $item->sale_price !== null ? (float) $item->sale_price : (float) $item->price;
                $itemSubtotal = round($unitPrice * $quantity, 2);
                $subtotal += $itemSubtotal;

                $calculatedItems[] = [
                    'variant_id' => $variantId,
                    'product_name' => $item->product_name,
                    'variant_name' => $item->variant_name,
                    'sku' => $item->sku,
                    'unit_price' => $unitPrice,
                    'quantity' => $quantity,
                    'subtotal' => $itemSubtotal,
                ];
            }

            $voucher = $this->voucherService->resolve(
                $userId,
                $data['voucher_code'] ?? null,
                $subtotal,
                true
            );
            $discountAmount = $voucher['discount_amount'];
            $shippingFee = 0.0;
            $totalAmount = round($subtotal - $discountAmount + $shippingFee, 2);

            $paymentMethod = $data['payment_method'];
            $now = Carbon::now('UTC');
            $nowFormatted = $now->format('Y-m-d H:i:s.u');

            $paymentExpiresAt = null;

            $shippingAddressSnapshot = json_encode([
                'fullname' => trim($data['fullname']),
                'phone' => trim($data['phone']),
                'address' => trim($data['address']),
            ], JSON_UNESCAPED_UNICODE);

            // 5. Chuẩn bị orders: sinh order_number tạm thời không trùng
            $tempOrderNumber = 'TMP' . substr(str_replace('-', '', (string) Str::uuid()), 0, 17);

            $orderId = $this->orderRepository->createOrder([
                'order_number' => $tempOrderNumber,
                'user_id' => $userId,
                'status' => 'Pending',
                'subtotal' => $subtotal,
                'voucher_code' => $voucher['code'],
                'discount_amount' => $discountAmount,
                'shipping_fee' => $shippingFee,
                'total_amount' => $totalAmount,
                'shipping_address_snapshot' => $shippingAddressSnapshot,
                'payment_method' => $paymentMethod,
                'payment_expires_at' => $paymentExpiresAt,
                'note' => !empty($data['note']) ? trim($data['note']) : null,
                'created_at' => $nowFormatted,
                'updated_at' => $nowFormatted,
            ]);

            $orderNumber = 'ORD-' . str_pad((string) $orderId, 8, '0', STR_PAD_LEFT);
            $this->orderRepository->updateOrderNumber($orderId, $orderNumber);
            $this->voucherService->redeem($voucher, $userId, $orderId, $nowFormatted);

            // 6. Thêm order_items
            foreach ($calculatedItems as &$cItem) {
                $cItem['order_id'] = $orderId;
                $cItem['created_at'] = $nowFormatted;
            }
            unset($cItem);

            $this->orderRepository->createOrderItems($calculatedItems);

            // 7. Tạo bản ghi payments
            $paymentId = $this->paymentRepository->createPayment([
                'order_id' => $orderId,
                'method' => $paymentMethod,
                'status' => 'Pending',
                'amount' => $totalAmount,
                'paid_at' => null,
                'created_at' => $nowFormatted,
                'updated_at' => $nowFormatted,
            ]);

            $this->orderStatusHistoryRepository->create([
                'order_id' => $orderId,
                'actor_user_id' => $userId,
                'from_status' => null,
                'to_status' => 'Pending',
                'action' => 'checkout_created',
                'created_at' => $nowFormatted,
            ]);

            $paymentInstructions = $paymentMethod === 'VietQR'
                ? $this->vietQrService->buildInstructions($orderNumber, $totalAmount)
                : null;

            // 8. Xóa giỏ hàng
            $this->cartRepository->clearCartItems((int) $cart->id);

            // 9. Trả về kết quả với các trường ID được ép kiểu (string) theo chuẩn DTO
            $formattedItems = array_map(function ($cItem) {
                return [
                    'order_id' => (string) $cItem['order_id'],
                    'variant_id' => $cItem['variant_id'] !== null ? (string) $cItem['variant_id'] : null,
                    'product_name' => $cItem['product_name'],
                    'variant_name' => $cItem['variant_name'],
                    'sku' => $cItem['sku'],
                    'unit_price' => $cItem['unit_price'],
                    'quantity' => $cItem['quantity'],
                    'subtotal' => $cItem['subtotal'],
                ];
            }, $calculatedItems);

            return [
                'order_id' => (string) $orderId,
                'order_number' => $orderNumber,
                'status' => 'Pending',
                'subtotal' => $subtotal,
                'voucher_code' => $voucher['code'],
                'discount_amount' => $discountAmount,
                'shipping_fee' => $shippingFee,
                'total_amount' => $totalAmount,
                'payment_method' => $paymentMethod,
                'payment_expires_at' => $paymentExpiresAt,
                'shipping_address' => json_decode($shippingAddressSnapshot, true),
                'items' => $formattedItems,
                'payment' => [
                    'id' => (string) $paymentId,
                    'order_id' => (string) $orderId,
                    'method' => $paymentMethod,
                    'status' => 'Pending',
                    'amount' => $totalAmount,
                    'paid_at' => null,
                ],
                'payment_url' => null,
                'payment_instructions' => $paymentInstructions,
            ];
        }));
    }
}
