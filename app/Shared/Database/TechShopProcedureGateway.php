<?php

namespace App\Shared\Database;

use App\Shared\Exceptions\BusinessException;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

/**
 * Cổng gọi trực tiếp 4 Stored Procedures và 2 Views của TechShop trên Microsoft SQL Server
 * bằng Parameterized Query (khớp bộ script trong thư mục database/sql/).
 */
class TechShopProcedureGateway
{
    /**
     * Bảng ánh xạ mã lỗi nghiệp vụ T-SQL (THROW 50001..50024) sang HTTP status & mã lỗi API.
     *
     * @var array<int, array{0: string, 1: int, 2: string}>
     */
    private const ERROR_MAP = [
        50001 => ['INVALID_PAYMENT_METHOD', 422, 'Phương thức thanh toán chỉ hỗ trợ COD hoặc VietQR.'],
        50002 => ['INVALID_SHIPPING_FEE', 422, 'Phí vận chuyển không được âm.'],
        50003 => ['INVALID_SHIPPING_INFO', 422, 'Thông tin người nhận hàng không được để trống.'],
        50004 => ['USER_INACTIVE', 403, 'Tài khoản người dùng không tồn tại hoặc đang bị tạm khóa.'],
        50005 => ['EMPTY_CART', 422, 'Giỏ hàng đang trống, không thể tạo đơn hàng.'],
        50006 => ['ITEM_UNAVAILABLE', 409, 'Sản phẩm hoặc biến thể trong giỏ đã ngừng kinh doanh.'],
        50007 => ['INSUFFICIENT_STOCK', 409, 'Sản phẩm không đủ số lượng tồn kho để đáp ứng đơn hàng.'],

        50010 => ['INVALID_TRANSACTION_REF', 422, 'Mã tham chiếu giao dịch không được để trống.'],
        50011 => ['RESOURCE_NOT_FOUND', 404, 'Không tìm thấy đơn hàng.'],
        50012 => ['RESOURCE_NOT_FOUND', 404, 'Không tìm thấy bản ghi thanh toán của đơn hàng.'],
        50013 => ['ORDER_ALREADY_PAID', 409, 'Đơn hàng này đã được xác nhận thanh toán trước đó.'],
        50014 => ['INVALID_PAYMENT_STATUS', 409, 'Trạng thái thanh toán hiện tại không cho phép xác nhận.'],
        50015 => ['DUPLICATE_TRANSACTION_REF', 409, 'Mã tham chiếu giao dịch này đã được sử dụng cho đơn hàng khác.'],
        50016 => ['INVALID_VIETQR_PAYMENT_STATE', 409, 'Đơn VietQR chỉ được xác nhận thanh toán khi đang ở trạng thái Pending.'],
        50017 => ['INVALID_COD_PAYMENT_STATE', 409, 'Đơn COD chỉ được xác nhận thanh toán khi đang ở trạng thái Shipped hoặc Delivered.'],

        50020 => ['RESOURCE_NOT_FOUND', 404, 'Không tìm thấy đơn hàng cần hủy.'],
        50021 => ['FORBIDDEN', 403, 'Bạn không có quyền hủy đơn hàng của người dùng khác.'],
        50022 => ['ORDER_CANNOT_BE_CANCELLED', 409, 'Đơn hàng ở trạng thái hiện tại không thể hủy.'],
        50023 => ['ORDER_CANNOT_BE_CANCELLED', 409, 'Khách hàng chỉ được tự hủy đơn hàng ở trạng thái Pending.'],
        50024 => ['ORDER_ALREADY_PAID', 409, 'Khách hàng không thể tự hủy đơn hàng đã thanh toán.'],
    ];

    /**
     * Kiểm tra ứng dụng có đang cấu hình chạy trực tiếp qua Stored Procedures SQL Server hay không.
     */
    public function isEnabled(): bool
    {
        return DB::getDriverName() === 'sqlsrv'
            && filter_var(env('TECHSHOP_USE_SQLSRV_SP', false), FILTER_VALIDATE_BOOL);
    }

    /**
     * Gọi dbo.usp_CreateOrder (đọc trực tiếp dbo.carts + dbo.cart_items theo variant_id ASC,
     * trừ kho nguyên tử trên dbo.inventory, tạo orders/order_items/payments và xóa cart_items
     * trong 1 Transaction).
     */
    public function createOrder(
        int $userId,
        string $paymentMethod,
        string $shippingName,
        string $shippingPhone,
        string $shippingAddress,
        float $shippingFee = 0.0,
        ?string $note = null,
        ?string $voucherCode = null,
        float $discountAmount = 0.0
    ): object {
        return $this->executeWithErrorMapping(function () use (
            $userId,
            $paymentMethod,
            $shippingName,
            $shippingPhone,
            $shippingAddress,
            $shippingFee,
            $note,
            $voucherCode,
            $discountAmount
        ): object {
            $rows = DB::select(
                'EXEC dbo.usp_CreateOrder ?, ?, ?, ?, ?, ?, ?, ?, ?',
                [
                    $userId,
                    $paymentMethod,
                    trim($shippingName),
                    trim($shippingPhone),
                    trim($shippingAddress),
                    $shippingFee,
                    $note !== null && trim($note) !== '' ? trim($note) : null,
                    $voucherCode !== null && trim($voucherCode) !== '' ? trim($voucherCode) : null,
                    $discountAmount,
                ]
            );

            if (empty($rows)) {
                throw new BusinessException('CREATE_ORDER_FAILED', 'Không nhận được kết quả từ dbo.usp_CreateOrder.', 500);
            }

            return $rows[0];
        });
    }

    /**
     * Gọi dbo.usp_ConfirmPayment (khóa Orders -> Payments bằng UPDLOCK, ROWLOCK).
     */
    public function confirmPayment(
        string $orderNumber,
        string $transactionReference,
        ?string $note = null
    ): object {
        return $this->executeWithErrorMapping(function () use ($orderNumber, $transactionReference, $note): object {
            $rows = DB::select(
                'EXEC dbo.usp_ConfirmPayment ?, ?, ?',
                [
                    $orderNumber,
                    trim($transactionReference),
                    $note !== null && trim($note) !== '' ? trim($note) : null,
                ]
            );

            if (empty($rows)) {
                throw new BusinessException('CONFIRM_PAYMENT_FAILED', 'Không nhận được kết quả từ dbo.usp_ConfirmPayment.', 500);
            }

            return $rows[0];
        });
    }

    /**
     * Gọi dbo.usp_CancelOrder (khóa Orders -> Payments và hoàn kho theo VariantId ASC).
     */
    public function cancelOrder(
        string $orderNumber,
        int $actorUserId,
        bool $isAdmin = false,
        ?string $reason = null
    ): object {
        return $this->executeWithErrorMapping(function () use ($orderNumber, $actorUserId, $isAdmin, $reason): object {
            $rows = DB::select(
                'EXEC dbo.usp_CancelOrder ?, ?, ?, ?',
                [
                    $orderNumber,
                    $actorUserId,
                    $isAdmin ? 1 : 0,
                    $reason !== null && trim($reason) !== '' ? trim($reason) : null,
                ]
            );

            if (empty($rows)) {
                throw new BusinessException('CANCEL_ORDER_FAILED', 'Không nhận được kết quả từ dbo.usp_CancelOrder.', 500);
            }

            return $rows[0];
        });
    }

    /**
     * Gọi dbo.usp_GetRevenueReport thống kê doanh thu theo danh mục & nhãn hàng.
     *
     * @return array<int, object>
     */
    public function getRevenueReport(?string $fromDate = null, ?string $toDate = null): array
    {
        return DB::select('EXEC dbo.usp_GetRevenueReport ?, ?', [$fromDate, $toDate]);
    }

    /**
     * Tra cứu chi tiết đơn hàng từ View dbo.vw_OrderDetails.
     *
     * @return array<int, object>
     */
    public function getOrderDetailsByNumber(string $orderNumber): array
    {
        return DB::select(
            'SELECT * FROM dbo.vw_OrderDetails WHERE OrderNumber = ? ORDER BY OrderItemId ASC',
            [$orderNumber]
        );
    }

    /**
     * Tra cứu tổng hợp doanh thu theo ngày từ View dbo.vw_RevenueSummary.
     *
     * @return array<int, object>
     */
    public function getRevenueSummary(?string $fromDate = null, ?string $toDate = null): array
    {
        return DB::select(
            'SELECT * FROM dbo.vw_RevenueSummary
             WHERE (? IS NULL OR RevenueDate >= ?)
               AND (? IS NULL OR RevenueDate <= ?)
             ORDER BY RevenueDate DESC, GrossRevenue DESC',
            [$fromDate, $fromDate, $toDate, $toDate]
        );
    }

    /**
     * @template T
     * @param callable(): T $callback
     * @return T
     */
    private function executeWithErrorMapping(callable $callback): mixed
    {
        return SqlServerRetry::run(function () use ($callback) {
            try {
                return $callback();
            } catch (QueryException $e) {
                $errorCode = SqlServerRetry::extractSqlServerErrorNumber($e);
                if ($errorCode !== null && isset(self::ERROR_MAP[$errorCode])) {
                    [$apiCode, $httpStatus, $message] = self::ERROR_MAP[$errorCode];
                    throw new BusinessException($apiCode, $message, $httpStatus);
                }

                throw $e;
            }
        });
    }
}
