/* ============================================================================
   THỰC NGHIỆM 3: SO SÁNH CÁC MỨC CÔ LẬP (ISOLATION LEVELS)
   Mở 2 cửa sổ truy vấn (Cửa sổ 1 và Cửa sổ 2) để chạy từng bài test 3A, 3B, 3C.
   ============================================================================ */

USE TechShopDB;
GO

/* -------- BÀI 3A: ĐỌC DỮ LIỆU RÁC (DIRTY READ) -------- */
-- [CỬA SỔ 1] Sửa tạm giá xuống 1 triệu, đợi 6 giây rồi hủy (ROLLBACK):
/*
BEGIN TRANSACTION;
    UPDATE dbo.product_variants SET sale_price = 1000000 WHERE id = 1;
    WAITFOR DELAY '00:00:06';
ROLLBACK TRANSACTION;
*/

-- [CỬA SỔ 2] Chạy NGAY lúc Cửa sổ 1 đang đợi 6 giây:
-- Thử lần 1 với READ UNCOMMITTED -> đọc ngay giá rác 1,000,000!
-- Thử lần 2 với READ COMMITTED   -> phải chờ Cửa sổ 1 hủy rồi đọc đúng giá thật!
/*
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED; -- Đổi sang READ COMMITTED để so sánh
SELECT id, sku, sale_price FROM dbo.product_variants WHERE id = 1;
*/


/* -------- BÀI 3B: ĐỌC 2 LẦN KHÁC NHAU (NON-REPEATABLE READ) -------- */
-- [CỬA SỔ 1] Đọc giá 2 lần cách nhau 6 giây:
-- Thử lần 1 với READ COMMITTED  -> 2 lần đọc ra 2 giá khác nhau!
-- Thử lần 2 với REPEATABLE READ -> Cửa sổ 2 bị chặn, 2 lần đọc giống hệt nhau!
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED; -- Đổi sang REPEATABLE READ để so sánh
BEGIN TRANSACTION;
    SELECT N'Lan 1' AS Buoc, sale_price FROM dbo.product_variants WHERE id = 1;
    WAITFOR DELAY '00:00:06';
    SELECT N'Lan 2' AS Buoc, sale_price FROM dbo.product_variants WHERE id = 1;
COMMIT TRANSACTION;
*/

-- [CỬA SỔ 2] Chạy trong lúc Cửa sổ 1 đang đợi 6 giây:
/*
UPDATE dbo.product_variants SET sale_price = 26990000 WHERE id = 1;
-- Chạy xong nhớ trả giá cũ: UPDATE dbo.product_variants SET sale_price = 27990000 WHERE id = 1;
*/


/* -------- BÀI 3C: PHÁT SINH DÒNG MỚI (PHANTOM READ) -------- */
-- Chuẩn bị giỏ hàng cho khách số 2
DELETE FROM dbo.cart_items WHERE cart_id = 1;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 1, 1);
GO

-- [CỬA SỔ 1] Đếm số đơn chờ xác nhận 2 lần cách nhau 6 giây:
-- Thử lần lượt: REPEATABLE READ (lần 2 tăng thêm 1)
--               SERIALIZABLE    (chặn Cửa sổ 2, 2 lần bằng nhau)
--               SNAPSHOT        (không chặn Cửa sổ 2, 2 lần vẫn bằng nhau!)
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ; -- Đổi sang SERIALIZABLE hoặc SNAPSHOT
BEGIN TRANSACTION;
    SELECT N'Dem 1' AS Buoc, COUNT(*) AS SoDonCho FROM dbo.orders WHERE status = N'Pending';
    WAITFOR DELAY '00:00:06';
    SELECT N'Dem 2' AS Buoc, COUNT(*) AS SoDonCho FROM dbo.orders WHERE status = N'Pending';
COMMIT TRANSACTION;
*/

-- [CỬA SỔ 2] Chạy trong lúc Cửa sổ 1 đang đợi 6 giây để thêm 1 đơn mới:
/*
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Khách Test', @shipping_phone = N'0902000002',
    @shipping_address = N'TP.HCM';
*/
GO
