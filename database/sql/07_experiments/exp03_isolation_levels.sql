/* ============================================================================
   TechShop Database - Thực nghiệm 3: So sánh các Isolation Levels
   File: 07_experiments/exp03_isolation_levels.sql
   Mục tiêu:
     - 3A: Dirty Read (READ UNCOMMITTED vs READ COMMITTED)
     - 3B: Non-repeatable Read (READ COMMITTED vs REPEATABLE READ)
     - 3C: Phantom Read (REPEATABLE READ vs SERIALIZABLE vs SNAPSHOT)
   ============================================================================ */

USE TechShopDB;
GO

/* --- 3A. DIRTY READ --- */
-- [SESSION A]
/*
BEGIN TRANSACTION;
    UPDATE dbo.ProductVariants SET SalePrice = 1000000 WHERE VariantId = 1;
    -- (Cho Session B đọc ở đây, sau đó chạy ROLLBACK)
ROLLBACK TRANSACTION;
*/

-- [SESSION B - Lần 1: READ UNCOMMITTED -> đọc nhầm giá 1,000,000]
/*
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT VariantId, Sku, SalePrice FROM dbo.ProductVariants WHERE VariantId = 1;
*/

-- [SESSION B - Lần 2: READ COMMITTED -> bị BLOCK chờ A ROLLBACK rồi đọc đúng 27,990,000]
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT VariantId, Sku, SalePrice FROM dbo.ProductVariants WHERE VariantId = 1;
*/


/* --- 3B. NON-REPEATABLE READ --- */
-- [SESSION A] — Chạy lần 1 với READ COMMITTED, lần 2 đổi thành REPEATABLE READ
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    SELECT VariantId, Price, SalePrice FROM dbo.ProductVariants WHERE VariantId = 1; -- Đọc lần 1
    -- (Cho Session B chạy UPDATE & COMMIT, sau đó chạy lại SELECT bên dưới)
    SELECT VariantId, Price, SalePrice FROM dbo.ProductVariants WHERE VariantId = 1; -- Đọc lần 2
COMMIT TRANSACTION;
*/
-- [SESSION B]
/*
UPDATE dbo.ProductVariants SET SalePrice = 27500000 WHERE VariantId = 1;
*/
-- Reset giá sau 3B: UPDATE dbo.ProductVariants SET SalePrice = 27990000 WHERE VariantId = 1;


/* --- 3C. PHANTOM READ --- */
-- (Nếu kiểm thử thêm SNAPSHOT: ALTER DATABASE TechShopDB SET ALLOW_SNAPSHOT_ISOLATION ON;)

-- [SESSION A] — Test lần lượt REPEATABLE READ -> SERIALIZABLE -> SNAPSHOT
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT COUNT(*) AS Pending_Read1 FROM dbo.Orders WHERE Status = N'Pending';
    -- (Cho Session B đặt thêm 1 đơn Pending mới, sau đó chạy lại câu đếm)
    SELECT COUNT(*) AS Pending_Read2 FROM dbo.Orders WHERE Status = N'Pending';
COMMIT TRANSACTION;
*/

-- [SESSION B] — Tạo thêm 1 đơn Pending mới giữa 2 lần đếm của A:
/*
DELETE FROM dbo.CartItems WHERE UserId = 2;
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (2, 10, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 2, @PaymentMethod = N'COD',
    @ShippingName = N'Test Phantom', @ShippingPhone = N'0902000002',
    @ShippingAddress = N'TP.HCM', @ShippingFee = 0;
*/
GO
