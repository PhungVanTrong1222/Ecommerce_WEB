/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 01_schema/02_indexes.sql
   Mục đích: Tạo 3 Nonclustered Index cơ bản cho các truy vấn tìm kiếm và JOIN
             phổ biến nhất (bên cạnh Clustered Index mặc định trên Primary Key).
   ============================================================================ */

USE TechShopDB;
GO

-- 1. Tăng tốc lọc sản phẩm theo Danh mục và Nhãn hàng
CREATE NONCLUSTERED INDEX IX_Products_Category_Brand
    ON dbo.Products (CategoryId, BrandId);
GO

-- 2. Tăng tốc tra cứu lịch sử đơn hàng theo khách hàng (mới nhất trước)
CREATE NONCLUSTERED INDEX IX_Orders_UserId_CreatedAt
    ON dbo.Orders (UserId, CreatedAt DESC);
GO

-- 3. Tăng tốc JOIN lấy danh sách chi tiết sản phẩm của một đơn hàng
CREATE NONCLUSTERED INDEX IX_OrderItems_OrderId
    ON dbo.OrderItems (OrderId);
GO
