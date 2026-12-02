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
    o.id              AS OrderId,
    o.order_number    AS OrderNumber,
    o.user_id         AS UserId,
    u.fullname        AS CustomerName,
    u.email           AS CustomerEmail,
    o.status          AS OrderStatus,
    o.payment_method  AS PaymentMethod,
    o.subtotal        AS OrderSubtotal,
    o.discount_amount AS DiscountAmount,
    o.shipping_fee    AS ShippingFee,
    o.total_amount    AS TotalAmount,
    o.created_at      AS OrderedAt,
    oi.id             AS OrderItemId,
    oi.variant_id     AS VariantId,
    oi.product_name   AS ProductName,
    oi.variant_name   AS VariantName,
    oi.sku            AS Sku,
    oi.unit_price     AS UnitPrice,
    oi.quantity       AS Quantity,
    oi.subtotal       AS ItemSubtotal
FROM dbo.orders AS o
INNER JOIN dbo.users       AS u  ON u.id        = o.user_id
INNER JOIN dbo.order_items AS oi ON oi.order_id = o.id;
GO
