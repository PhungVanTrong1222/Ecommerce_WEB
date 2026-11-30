/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 03_views/vw_RevenueSummary.sql
   Mục đích: Thống kê doanh thu theo ngày, danh mục và nhãn hàng đối với
             các đơn hàng đã thanh toán thành công (Payments.Status = 'Paid')
             và không bị hủy.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER VIEW dbo.vw_RevenueSummary
AS
SELECT
    CAST(p.PaidAt AS DATE)             AS RevenueDate,
    ISNULL(c.Name, N'(Đã ngừng bán)')  AS CategoryName,
    ISNULL(b.Name, N'(Đã ngừng bán)')  AS BrandName,
    COUNT(DISTINCT o.OrderId)          AS PaidOrderCount,
    SUM(oi.Quantity)                   AS UnitsSold,
    SUM(oi.Subtotal)                   AS GrossRevenue
FROM dbo.Orders AS o
INNER JOIN dbo.Payments        AS p  ON p.OrderId    = o.OrderId
INNER JOIN dbo.OrderItems      AS oi ON oi.OrderId   = o.OrderId
LEFT  JOIN dbo.ProductVariants AS pv ON pv.VariantId = oi.VariantId
LEFT  JOIN dbo.Products        AS pr ON pr.ProductId = pv.ProductId
LEFT  JOIN dbo.Categories      AS c  ON c.CategoryId = pr.CategoryId
LEFT  JOIN dbo.Brands          AS b  ON b.BrandId    = pr.BrandId
WHERE o.Status <> N'Cancelled'
  AND p.Status = N'Paid'
GROUP BY
    CAST(p.PaidAt AS DATE),
    ISNULL(c.Name, N'(Đã ngừng bán)'),
    ISNULL(b.Name, N'(Đã ngừng bán)');
GO
