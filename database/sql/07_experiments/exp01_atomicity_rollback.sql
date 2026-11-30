/* ============================================================================
   TechShop Database - Thực nghiệm 1: Atomicity & Rollback (bao gồm CartItems)
   File: 07_experiments/exp01_atomicity_rollback.sql
   Mục tiêu:
     Khách (UserId = 2) có 2 sản phẩm trong giỏ CartItems: Variant 1 (mua 1 - đủ)
     và Variant 2 (mua 99 - vượt tồn kho). Khi gọi dbo.usp_CreateOrder:
     - Transaction phải ROLLBACK toàn bộ.
     - Tồn kho Variant 1 giữ nguyên, không sinh Orders/OrderItems/Payments dở dang.
     - Giỏ hàng CartItems của khách vẫn được giữ nguyên để khách sửa số lượng!
   ============================================================================ */

USE TechShopDB;
GO

-- 1. Nạp giỏ hàng cho UserId = 2 và ghi nhận trạng thái TRƯỚC khi test
DELETE FROM dbo.CartItems WHERE UserId = 2;
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (2, 1, 1), (2, 2, 99);

SELECT VariantId, Quantity FROM dbo.Inventory WHERE VariantId IN (1, 2) ORDER BY VariantId;
SELECT COUNT(*) AS OrderCountBefore FROM dbo.Orders;
SELECT * FROM dbo.CartItems WHERE UserId = 2;
GO

-- 2. Gọi dbo.usp_CreateOrder (sẽ gặp lỗi 50007 ở Variant 2 và ROLLBACK toàn bộ)
BEGIN TRY
    EXEC dbo.usp_CreateOrder
        @UserId          = 2,
        @PaymentMethod   = N'COD',
        @ShippingName    = N'Trần Minh Anh',
        @ShippingPhone   = N'0902000002',
        @ShippingAddress = N'120 Điện Biên Phủ, Bình Thạnh, TP.HCM',
        @ShippingFee     = 30000,
        @Note            = N'Test Atomicity Rollback';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH;
GO

-- 3. Kiểm tra SAU khi test: tồn kho Variant 1 & 2 giữ nguyên, OrderCount không đổi, CartItems vẫn còn đủ 2 dòng!
SELECT VariantId, Quantity FROM dbo.Inventory WHERE VariantId IN (1, 2) ORDER BY VariantId;
SELECT COUNT(*) AS OrderCountAfter FROM dbo.Orders;
SELECT * FROM dbo.CartItems WHERE UserId = 2;

-- Dọn giỏ hàng test
DELETE FROM dbo.CartItems WHERE UserId = 2;
GO
