/* ============================================================================
   THỰC NGHIỆM 2: BÁN VƯỢT TỒN KHO (LOST UPDATE) & CÁCH KHẮC PHỤC
   Chuẩn bị: Mở 2 cửa sổ truy vấn (Cửa sổ 1 và Cửa sổ 2) trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

-- Chuẩn bị: Đặt tồn kho sản phẩm số 2 còn đúng 1 chiếc
UPDATE dbo.inventory SET quantity = 1 WHERE variant_id = 2;
GO

/* ---------------- PHẦN A: TÁI HIỆN LỖI LOST UPDATE (KHÔNG KHÓA) ---------------- */
-- [CỬA SỔ 1] Chạy bước 1 trước (chưa chạy COMMIT):
/*
BEGIN TRANSACTION;
    DECLARE @ton1 INT;
    SELECT @ton1 = quantity FROM dbo.inventory WHERE variant_id = 2; -- Đọc được 1
    SELECT @ton1 AS CuaSo1_DocDuoc;
    -- Dừng ở đây -> sang Cửa sổ 2 chạy đọc -> quay lại chạy 2 dòng dưới:
    UPDATE dbo.inventory SET quantity = @ton1 - 1 WHERE variant_id = 2; -- Ghi 0
COMMIT TRANSACTION;
*/

-- [CỬA SỔ 2] Chạy đọc ngay lúc Cửa sổ 1 vừa đọc xong:
/*
BEGIN TRANSACTION;
    DECLARE @ton2 INT;
    SELECT @ton2 = quantity FROM dbo.inventory WHERE variant_id = 2; -- Cũng đọc được 1!
    SELECT @ton2 AS CuaSo2_DocDuoc;
    -- Chờ Cửa sổ 1 COMMIT rồi chạy 2 dòng dưới:
    UPDATE dbo.inventory SET quantity = @ton2 - 1 WHERE variant_id = 2; -- Ghi đè 0 -> Bán 2 chiếc cho 1 chiếc kho!
COMMIT TRANSACTION;
*/

/* ---------------- PHẦN B: KHẮC PHỤC BẰNG TRỪ KHO NGUYÊN TỬ ---------------- */
-- Reset lại tồn kho = 1 và cho sản phẩm số 2 vào giỏ hàng khách số 3
UPDATE dbo.inventory SET quantity = 1 WHERE variant_id = 2;
DELETE FROM dbo.cart_items WHERE cart_id = 2;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 2, 1);
GO

-- [CỬA SỔ 1] Trừ kho nguyên tử và giữ khóa 5 giây để Cửa sổ 2 chạy vào cùng lúc:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory
    SET quantity = quantity - 1
    WHERE variant_id = 2 AND quantity >= 1; -- Lấy khóa X trên đúng dòng sản phẩm 2
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;
*/

-- [CỬA SỔ 2] Chạy NGAY trong lúc Cửa sổ 1 đang đợi 5 giây:
/*
EXEC dbo.usp_CreateOrder
    @user_id = 3, @payment_method = N'COD',
    @shipping_name = N'Lê Hoàng Nam', @shipping_phone = N'0903000003',
    @shipping_address = N'45 Võ Văn Tần, Quận 3, TP.HCM';
-- Kết quả: Cửa sổ 2 phải chờ Cửa sổ 1 xong, thấy kho = 0 -> bị chặn bằng lỗi 50007!
*/

-- [CỬA SỔ 3 - TÙY CHỌN] Chạy trong lúc Cửa sổ 1 đang đợi 5 giây để xem phiên bị chặn:
/*
SELECT session_id, blocking_session_id, wait_type
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks WHERE resource_database_id = DB_ID(N'TechShopDB');
*/
GO
