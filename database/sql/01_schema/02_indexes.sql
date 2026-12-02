/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 01_schema/02_indexes.sql
   Mục đích: Tạo 3 Nonclustered Index trọng yếu trên các bảng thật của TechShop.
   ============================================================================ */

USE TechShopDB;
GO

-- 1. Tăng tốc lọc sản phẩm theo danh mục và thương hiệu
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_products_category_brand' AND object_id = OBJECT_ID(N'dbo.products'))
    CREATE NONCLUSTERED INDEX IX_products_category_brand
        ON dbo.products (category_id, brand);
GO

-- 2. Tăng tốc tra cứu lịch sử đơn hàng của một khách hàng theo thời gian giảm dần
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_orders_user_created' AND object_id = OBJECT_ID(N'dbo.orders'))
    CREATE NONCLUSTERED INDEX IX_orders_user_created
        ON dbo.orders (user_id, created_at DESC);
GO

-- 3. Tăng tốc JOIN lấy chi tiết mặt hàng theo đơn và thao tác hoàn kho khi hủy đơn
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_order_items_order_id' AND object_id = OBJECT_ID(N'dbo.order_items'))
    CREATE NONCLUSTERED INDEX IX_order_items_order_id
        ON dbo.order_items (order_id);
GO

PRINT N'=== Đã tạo thành công 3 Nonclustered Index trọng yếu ===';
GO
