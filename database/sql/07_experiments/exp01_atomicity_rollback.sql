/* ============================================================================
   TechShop Database - Thực nghiệm 1: Kiểm chứng Atomicity và Rollback
   File: 07_experiments/exp01_atomicity_rollback.sql
   Mục tiêu:
     Nạp 2 mặt hàng vào dbo.cart_items cho User 2 (cart_id = 1):
       - variant_id = 1 (quantity = 1, đủ tồn kho)
       - variant_id = 2 (quantity = 99, vượt tồn kho)
     Khi gọi dbo.usp_CreateOrder, món 2 thất bại (50007) -> ROLLBACK toàn bộ:
     tồn kho variant_id = 1 nguyên vẹn, không sinh đơn dở dang, giỏ hàng còn nguyên.
   ============================================================================ */

USE TechShopDB;
GO

-- 1. Ghi nhận trạng thái TRƯỚC thực nghiệm
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id IN (1, 2);
SELECT COUNT(*) AS OrdersBefore FROM dbo.orders;

-- 2. Nạp giỏ hàng 2 món (món 1 đủ kho, món 2 vượt tồn kho)
DELETE FROM dbo.cart_items WHERE cart_id = 1;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity)
VALUES (1, 1, 1), (1, 2, 99);
SELECT * FROM dbo.cart_items WHERE cart_id = 1;

-- 3. Gọi dbo.usp_CreateOrder -> Kỳ vọng THROW 50007 và ROLLBACK toàn bộ
BEGIN TRY
    EXEC dbo.usp_CreateOrder
        @user_id          = 2,
        @payment_method   = N'COD',
        @shipping_name    = N'Trần Minh Anh',
        @shipping_phone   = N'0902000002',
        @shipping_address = N'123 Lê Lợi, Quận 1, TP.HCM',
        @shipping_fee     = 0;
END TRY
BEGIN CATCH
    PRINT N'Bắt được lỗi Rollback - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- 4. Kiểm tra lại trạng thái SAU thực nghiệm (khớp 100% với trạng thái trước đó)
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id IN (1, 2);
SELECT COUNT(*) AS OrdersAfter FROM dbo.orders;
SELECT * FROM dbo.cart_items WHERE cart_id = 1;
GO
