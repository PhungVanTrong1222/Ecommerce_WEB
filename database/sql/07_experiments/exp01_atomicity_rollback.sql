/* ============================================================================
   THỰC NGHIỆM 1: KIỂM CHỨNG TÍNH NGUYÊN TỬ (ATOMICITY & ROLLBACK)
   Ý tưởng: Cho 2 món vào giỏ hàng của khách số 2:
     - Món 1 (variant_id = 1): đặt 1 chiếc (còn đủ hàng).
     - Món 2 (variant_id = 2): đặt 99 chiếc (thiếu hàng).
   Khi đặt hàng -> Món 2 báo lỗi -> toàn bộ giao dịch ROLLBACK:
     tồn kho món 1 không bị trừ, không sinh đơn hàng, giỏ hàng còn nguyên.
   ============================================================================ */

USE TechShopDB;
GO

-- 1. Xem tồn kho và số đơn TRƯỚC khi đặt hàng
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id IN (1, 2);
SELECT COUNT(*) AS SoDonTruoc FROM dbo.orders;

-- 2. Thêm 2 món vào giỏ hàng số 1 (của khách số 2)
DELETE FROM dbo.cart_items WHERE cart_id = 1;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity)
VALUES (1, 1, 1), (1, 2, 99);

-- 3. Gọi thủ tục đặt hàng (kỳ vọng báo lỗi 50007 và tự động ROLLBACK)
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Trần Minh Anh', @shipping_phone = N'0902000002',
    @shipping_address = N'123 Lê Lợi, Quận 1, TP.HCM';

-- 4. Kiểm tra lại SAU khi lỗi -> mọi dữ liệu đều giữ nguyên như lúc đầu
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id IN (1, 2);
SELECT COUNT(*) AS SoDonSau FROM dbo.orders;
SELECT * FROM dbo.cart_items WHERE cart_id = 1;
GO
