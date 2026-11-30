/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 03_views/vw_OrderDetails.sql
   Mục đích: Hiển thị thông tin đầy đủ của đơn hàng kèm từng dòng chi tiết sản phẩm.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER VIEW dbo.vw_OrderDetails
AS
SELECT
    o.OrderId,
    o.OrderNumber,
    o.UserId,
    u.FullName        AS CustomerName,
    u.Email           AS CustomerEmail,
    o.Status          AS OrderStatus,
    o.PaymentMethod,
    o.Subtotal        AS OrderSubtotal,
    o.ShippingFee,
    o.TotalAmount,
    o.CreatedAt       AS OrderedAt,
    oi.OrderItemId,
    oi.VariantId,
    oi.ProductName,
    oi.VariantName,
    oi.Sku,
    oi.UnitPrice,
    oi.Quantity,
    oi.Subtotal       AS ItemSubtotal
FROM dbo.Orders AS o
INNER JOIN dbo.Users      AS u  ON u.UserId   = o.UserId
INNER JOIN dbo.OrderItems AS oi ON oi.OrderId = o.OrderId;
GO
