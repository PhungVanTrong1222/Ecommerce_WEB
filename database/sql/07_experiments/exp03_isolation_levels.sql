/* ============================================================================
   TechShop Database - Thực nghiệm 3: So sánh 5 Isolation Levels trên SQL Server
   File: 07_experiments/exp03_isolation_levels.sql
   Hướng dẫn: Mở 2 tab Session A và Session B trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

/* ============================================================================
   3A: DIRTY READ (READ UNCOMMITTED vs. READ COMMITTED)
   ============================================================================ */
-- [SESSION A] — Sửa giá tạm rồi đợi 6 giây sau đó ROLLBACK:
/*
BEGIN TRANSACTION;
    UPDATE dbo.product_variants SET sale_price = 1000000 WHERE id = 1;
    WAITFOR DELAY '00:00:06';
ROLLBACK TRANSACTION;
*/

-- [SESSION B - Test 1: READ UNCOMMITTED] — Chạy ngay lúc A đang WAITFOR DELAY:
/*
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT id, sku, sale_price FROM dbo.product_variants WHERE id = 1;
-- Kết quả: Đọc ngay giá rác 1,000,000 dù A sắp ROLLBACK!
*/

-- [SESSION B - Test 2: READ COMMITTED] — Chạy lại A, rồi chạy B:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT id, sku, sale_price FROM dbo.product_variants WHERE id = 1;
-- Kết quả: B bị BLOCK chờ A ROLLBACK rồi đọc đúng giá thật 27,990,000.
*/


/* ============================================================================
   3B: NON-REPEATABLE READ (READ COMMITTED vs. REPEATABLE READ)
   ============================================================================ */
-- [SESSION A] — Đổi giữa READ COMMITTED và REPEATABLE READ để so sánh:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED; -- Thử lại với REPEATABLE READ
BEGIN TRANSACTION;
    SELECT N'Read 1' AS Step, sale_price FROM dbo.product_variants WHERE id = 1;
    WAITFOR DELAY '00:00:06';
    SELECT N'Read 2' AS Step, sale_price FROM dbo.product_variants WHERE id = 1;
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy trong lúc Session A đang WAITFOR DELAY:
/*
UPDATE dbo.product_variants SET sale_price = 26990000 WHERE id = 1;
-- Reset lại sau test: UPDATE dbo.product_variants SET sale_price = 27990000 WHERE id = 1;
*/


/* ============================================================================
   3C: PHANTOM READ (REPEATABLE READ vs. SERIALIZABLE vs. SNAPSHOT)
   ============================================================================ */
-- Chuẩn bị giỏ hàng cho User 2 (cart_id = 1) để Session B tạo thêm 1 đơn Pending mới
DELETE FROM dbo.cart_items WHERE cart_id = 1;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 1, 1);
GO

-- [SESSION A] — Chạy thử lần lượt với REPEATABLE READ, SERIALIZABLE và SNAPSHOT:
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ; -- Thử lại với SERIALIZABLE và SNAPSHOT
BEGIN TRANSACTION;
    SELECT N'Count 1' AS Step, COUNT(*) AS PendingOrders FROM dbo.orders WHERE status = N'Pending';
    WAITFOR DELAY '00:00:06';
    SELECT N'Count 2' AS Step, COUNT(*) AS PendingOrders FROM dbo.orders WHERE status = N'Pending';
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy trong lúc Session A đang WAITFOR DELAY:
/*
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Test Phantom', @shipping_phone = N'0902000002',
    @shipping_address = N'TP.HCM', @shipping_fee = 0;
*/
GO
