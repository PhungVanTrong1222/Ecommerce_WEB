/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 03_views/vw_RevenueSummary.sql
   Mục đích: Thống kê doanh thu theo ngày, danh mục và thương hiệu đối với
             các đơn hàng đã thanh toán thành công (payments.status = 'Paid')
             và không bị hủy.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER VIEW dbo.vw_RevenueSummary
AS
SELECT
    CAST(p.paid_at AS DATE)              AS RevenueDate,
    ISNULL(c.name, N'(Đã ngừng bán)')    AS CategoryName,
    ISNULL(pr.brand, N'(Không rõ)')      AS BrandName,
    COUNT(DISTINCT o.id)                 AS PaidOrderCount,
    SUM(oi.quantity)                     AS UnitsSold,
    SUM(oi.subtotal)                     AS GrossRevenue
FROM dbo.orders AS o
INNER JOIN dbo.payments         AS p  ON p.order_id   = o.id
INNER JOIN dbo.order_items      AS oi ON oi.order_id  = o.id
LEFT  JOIN dbo.product_variants AS pv ON pv.id        = oi.variant_id
LEFT  JOIN dbo.products         AS pr ON pr.id        = pv.product_id
LEFT  JOIN dbo.categories       AS c  ON c.id         = pr.category_id
WHERE o.status <> N'Cancelled'
  AND p.status = N'Paid'
GROUP BY
    CAST(p.paid_at AS DATE),
    ISNULL(c.name, N'(Đã ngừng bán)'),
    ISNULL(pr.brand, N'(Không rõ)');
GO
