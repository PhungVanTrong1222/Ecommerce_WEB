/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 06_security_backup/01_roles_and_permissions.sql
   Mục đích: Thiết lập 2 Database Role cơ bản theo nguyên tắc Least Privilege:
             role_customer (khách hàng) và role_admin (quản trị viên).
   ============================================================================ */

USE master;
GO

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'login_techshop_customer')
    CREATE LOGIN login_techshop_customer WITH PASSWORD = N'TechShop@Cust2026!', CHECK_POLICY = ON;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'login_techshop_admin')
    CREATE LOGIN login_techshop_admin WITH PASSWORD = N'TechShop@Admin2026!', CHECK_POLICY = ON;
GO

USE TechShopDB;
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_customer')
    CREATE USER usr_customer FOR LOGIN login_techshop_customer;
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usr_admin')
    CREATE USER usr_admin FOR LOGIN login_techshop_admin;
GO

IF DATABASE_PRINCIPAL_ID(N'role_customer') IS NULL CREATE ROLE role_customer;
IF DATABASE_PRINCIPAL_ID(N'role_admin')    IS NULL CREATE ROLE role_admin;
GO

-- 1. Quyền cơ bản cho role_customer: đọc sản phẩm, thao tác giỏ hàng, gọi SP đặt/hủy đơn
GRANT SELECT                 ON dbo.Categories      TO role_customer;
GRANT SELECT                 ON dbo.Brands          TO role_customer;
GRANT SELECT                 ON dbo.Products        TO role_customer;
GRANT SELECT                 ON dbo.ProductVariants TO role_customer;
GRANT SELECT                 ON dbo.Inventory       TO role_customer;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.CartItems TO role_customer;
GRANT SELECT                 ON dbo.vw_OrderDetails TO role_customer;
GRANT EXECUTE                ON dbo.usp_CreateOrder TO role_customer;
GRANT EXECUTE                ON dbo.usp_CancelOrder TO role_customer;

-- Chặn sửa/xóa trực tiếp bảng giao dịch và tồn kho
DENY INSERT, UPDATE, DELETE  ON dbo.Inventory            TO role_customer;
DENY INSERT, UPDATE, DELETE  ON dbo.Orders               TO role_customer;
DENY INSERT, UPDATE, DELETE  ON dbo.Payments             TO role_customer;
DENY INSERT, UPDATE, DELETE  ON dbo.OrderStatusHistories TO role_customer;
DENY SELECT                  ON dbo.Users                TO role_customer;
GO

-- 2. Quyền cho role_admin: quản lý catalog, tồn kho, xử lý đơn/thanh toán và xem báo cáo
GRANT SELECT, INSERT, UPDATE ON dbo.Categories      TO role_admin;
GRANT SELECT, INSERT, UPDATE ON dbo.Brands          TO role_admin;
GRANT SELECT, INSERT, UPDATE ON dbo.Products        TO role_admin;
GRANT SELECT, INSERT, UPDATE ON dbo.ProductVariants TO role_admin;
GRANT SELECT, INSERT, UPDATE ON dbo.Inventory       TO role_admin;
GRANT SELECT, UPDATE         ON dbo.Orders          TO role_admin;
GRANT SELECT                 ON dbo.Users           TO role_admin;
GRANT SELECT                 ON dbo.vw_OrderDetails   TO role_admin;
GRANT SELECT                 ON dbo.vw_RevenueSummary TO role_admin;
GRANT EXECUTE                ON dbo.usp_ConfirmPayment TO role_admin;
GRANT EXECUTE                ON dbo.usp_CancelOrder    TO role_admin;
GRANT EXECUTE                ON dbo.usp_GetRevenueReport TO role_admin;

-- Không cho xóa lịch sử trạng thái và bản ghi thanh toán
DENY DELETE ON dbo.OrderStatusHistories TO role_admin;
DENY DELETE ON dbo.Payments             TO role_admin;
GO

ALTER ROLE role_customer ADD MEMBER usr_customer;
ALTER ROLE role_admin    ADD MEMBER usr_admin;
GO
