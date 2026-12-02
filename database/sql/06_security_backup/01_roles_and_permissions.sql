/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 06_security_backup/01_roles_and_permissions.sql
   Mục đích:
     Thiết lập phân quyền tối thiểu (Least Privilege) với 2 Database Roles:
       1. role_customer: xem catalog, quản lý carts/cart_items, đặt & hủy đơn qua SP.
       2. role_admin:    quản trị catalog/inventory, duyệt đơn, xác nhận thanh toán,
                         báo cáo; chặn DELETE chứng từ (payments, order_status_histories).
   ============================================================================ */

USE TechShopDB;
GO

IF DATABASE_PRINCIPAL_ID(N'role_customer') IS NULL CREATE ROLE role_customer;
IF DATABASE_PRINCIPAL_ID(N'role_admin')    IS NULL CREATE ROLE role_admin;
GO

-- 1. Cấp quyền cho role_customer
GRANT SELECT                         ON dbo.categories             TO role_customer;
GRANT SELECT                         ON dbo.products               TO role_customer;
GRANT SELECT                         ON dbo.product_variants       TO role_customer;
GRANT SELECT                         ON dbo.inventory              TO role_customer;
GRANT SELECT                         ON dbo.vw_OrderDetails        TO role_customer;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.carts                  TO role_customer;
GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.cart_items             TO role_customer;
GRANT EXECUTE                        ON dbo.usp_CreateOrder        TO role_customer;
GRANT EXECUTE                        ON dbo.usp_CancelOrder        TO role_customer;

-- Chặn khách hàng ghi thẳng các bảng giao dịch lõi và đọc bảng users
DENY INSERT, UPDATE, DELETE          ON dbo.inventory              TO role_customer;
DENY INSERT, UPDATE, DELETE          ON dbo.orders                 TO role_customer;
DENY INSERT, UPDATE, DELETE          ON dbo.order_items            TO role_customer;
DENY INSERT, UPDATE, DELETE          ON dbo.payments               TO role_customer;
DENY INSERT, UPDATE, DELETE          ON dbo.order_status_histories TO role_customer;
DENY SELECT                          ON dbo.users                  TO role_customer;
GO

-- 2. Cấp quyền cho role_admin
GRANT SELECT, INSERT, UPDATE         ON dbo.categories             TO role_admin;
GRANT SELECT, INSERT, UPDATE         ON dbo.products               TO role_admin;
GRANT SELECT, INSERT, UPDATE         ON dbo.product_variants       TO role_admin;
GRANT SELECT, INSERT, UPDATE         ON dbo.inventory              TO role_admin;
GRANT SELECT, UPDATE                 ON dbo.orders                 TO role_admin;
GRANT SELECT                         ON dbo.roles                  TO role_admin;
GRANT SELECT                         ON dbo.users                  TO role_admin;
GRANT SELECT                         ON dbo.order_items            TO role_admin;
GRANT SELECT                         ON dbo.payments               TO role_admin;
GRANT SELECT                         ON dbo.order_status_histories TO role_admin;
GRANT SELECT                         ON dbo.vw_OrderDetails        TO role_admin;
GRANT SELECT                         ON dbo.vw_RevenueSummary      TO role_admin;
GRANT EXECUTE                        ON dbo.usp_ConfirmPayment     TO role_admin;
GRANT EXECUTE                        ON dbo.usp_CancelOrder        TO role_admin;
GRANT EXECUTE                        ON dbo.usp_GetRevenueReport   TO role_admin;

-- Bảo toàn chứng từ thanh toán & lịch sử trạng thái đơn hàng
DENY DELETE                          ON dbo.payments               TO role_admin;
DENY DELETE                          ON dbo.order_status_histories TO role_admin;
GO

-- 3. Tạo 2 Database User không cần Server Login (WITHOUT LOGIN) để kiểm thử phân quyền
IF DATABASE_PRINCIPAL_ID(N'usr_customer') IS NULL CREATE USER usr_customer WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'usr_admin')    IS NULL CREATE USER usr_admin    WITHOUT LOGIN;
GO

ALTER ROLE role_customer ADD MEMBER usr_customer;
ALTER ROLE role_admin    ADD MEMBER usr_admin;
GO

PRINT N'=== Đã thiết lập 2 Database Roles (role_customer, role_admin) ===';
GO
