<?php

namespace App\Modules\Order\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Shared\Database\TechShopProcedureGateway;
use App\Shared\Helpers\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Controller báo cáo doanh thu và tra cứu chi tiết đơn hàng
 * khai thác trực tiếp dbo.usp_GetRevenueReport, dbo.vw_RevenueSummary và dbo.vw_OrderDetails.
 */
class AdminReportController extends Controller
{
    public function __construct(
        protected TechShopProcedureGateway $procedureGateway
    ) {}

    /**
     * GET /api/admin/reports/revenue?from_date=YYYY-MM-DD&to_date=YYYY-MM-DD
     */
    public function revenue(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'from_date' => ['nullable', 'date_format:Y-m-d'],
            'to_date' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:from_date'],
        ]);

        $fromDate = $validated['from_date'] ?? null;
        $toDate = $validated['to_date'] ?? null;

        if ($this->procedureGateway->isEnabled()) {
            return ApiResponse::success([
                'source' => 'sqlsrv_stored_procedure',
                'summary_by_category_brand' => $this->procedureGateway->getRevenueReport($fromDate, $toDate),
                'daily_breakdown' => $this->procedureGateway->getRevenueSummary($fromDate, $toDate),
            ]);
        }

        // Fallback khi chạy bằng lược đồ Laravel migrations
        $query = DB::table('orders as o')
            ->join('payments as p', 'p.order_id', '=', 'o.id')
            ->join('order_items as oi', 'oi.order_id', '=', 'o.id')
            ->leftJoin('product_variants as pv', 'pv.id', '=', 'oi.variant_id')
            ->leftJoin('products as pr', 'pr.id', '=', 'pv.product_id')
            ->leftJoin('categories as c', 'c.id', '=', 'pr.category_id')
            ->where('o.status', '<>', 'Cancelled')
            ->where('p.status', '=', 'Paid');

        if ($fromDate !== null) {
            $query->whereDate('p.paid_at', '>=', $fromDate);
        }
        if ($toDate !== null) {
            $query->whereDate('p.paid_at', '<=', $toDate);
        }

        $rows = $query
            ->selectRaw("COALESCE(c.name, N'(Đã ngừng bán)') as CategoryName")
            ->selectRaw("COALESCE(pr.brand, N'(Không rõ)') as BrandName")
            ->selectRaw('COUNT(DISTINCT o.id) as TotalPaidOrders')
            ->selectRaw('SUM(oi.quantity) as TotalUnitsSold')
            ->selectRaw('SUM(oi.subtotal) as TotalRevenue')
            ->groupByRaw("COALESCE(c.name, N'(Đã ngừng bán)'), COALESCE(pr.brand, N'(Không rõ)')")
            ->orderByDesc('TotalRevenue')
            ->get();

        return ApiResponse::success([
            'source' => 'query_builder',
            'summary_by_category_brand' => $rows,
        ]);
    }

    /**
     * GET /api/admin/reports/orders/{orderNumber}
     */
    public function orderDetailView(string $orderNumber): JsonResponse
    {
        if ($this->procedureGateway->isEnabled()) {
            $rows = $this->procedureGateway->getOrderDetailsByNumber($orderNumber);

            return ApiResponse::success([
                'source' => 'dbo.vw_OrderDetails',
                'order_number' => $orderNumber,
                'rows' => $rows,
            ]);
        }

        $rows = DB::table('orders as o')
            ->join('users as u', 'u.id', '=', 'o.user_id')
            ->join('order_items as oi', 'oi.order_id', '=', 'o.id')
            ->where('o.order_number', $orderNumber)
            ->orderBy('oi.id', 'asc')
            ->select([
                'o.id as OrderId',
                'o.order_number as OrderNumber',
                'u.fullname as CustomerName',
                'u.email as CustomerEmail',
                'o.status as OrderStatus',
                'o.payment_method as PaymentMethod',
                'o.total_amount as TotalAmount',
                'oi.product_name as ProductName',
                'oi.variant_name as VariantName',
                'oi.sku as Sku',
                'oi.unit_price as UnitPrice',
                'oi.quantity as Quantity',
                'oi.subtotal as ItemSubtotal',
            ])
            ->get();

        return ApiResponse::success([
            'source' => 'query_builder',
            'order_number' => $orderNumber,
            'rows' => $rows,
        ]);
    }
}
