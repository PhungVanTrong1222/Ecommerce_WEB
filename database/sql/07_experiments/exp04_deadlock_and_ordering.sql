/* ============================================================================
   THỰC NGHIỆM 4: TÁI HIỆN 4 KỊCH BẢN DEADLOCK (LỖI 1205) & CÁCH PHÒNG TRÁNH
   Mở 2 cửa sổ truy vấn (Cửa sổ 1 và Cửa sổ 2) và chạy song song từng kịch bản.
   ============================================================================ */

USE TechShopDB;
GO

UPDATE dbo.inventory SET quantity = 10 WHERE variant_id IN (1, 2);
GO

/* -------- KỊCH BẢN DL-01: 2 PHIÊN ĐẶT HÀNG KHÓA NGƯỢC CHIỀU (1->2 vs 2->1) -------- */
-- [CỬA SỔ 1] Khóa sản phẩm 1 trước, đợi 5 giây rồi khóa sản phẩm 2:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
COMMIT TRANSACTION;
*/
-- [CỬA SỔ 2] Chạy ngay sau Cửa sổ 1: khóa sản phẩm 2 trước rồi khóa sản phẩm 1 -> Báo lỗi 1205!
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
COMMIT TRANSACTION;
*/


/* -------- KỊCH BẢN DL-02: ĐẶT HÀNG (TRỪ 1->2) VS HỦY ĐƠN (HOÀN 2->1) -------- */
-- [CỬA SỔ 1] Đặt hàng trừ kho 1 -> 2:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
COMMIT TRANSACTION;
*/
-- [CỬA SỔ 2] Hủy đơn hoàn kho ngược chiều 2 -> 1 -> Báo lỗi 1205!
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity + 1 WHERE variant_id = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity + 1 WHERE variant_id = 1;
COMMIT TRANSACTION;
*/


/* -------- KỊCH BẢN DL-03: KHÓA NGƯỢC BẢNG PAYMENTS <-> ORDERS -------- */
-- [CỬA SỔ 1] Khóa payments trước rồi mới khóa orders:
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.payments WITH (UPDLOCK, ROWLOCK) WHERE order_id = 3;
    WAITFOR DELAY '00:00:05';
    SELECT id FROM dbo.orders   WITH (UPDLOCK, ROWLOCK) WHERE id = 3;
COMMIT TRANSACTION;
*/
-- [CỬA SỔ 2] Khóa orders trước rồi mới khóa payments -> Báo lỗi 1205!
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders   WITH (UPDLOCK, ROWLOCK) WHERE id = 3;
    WAITFOR DELAY '00:00:05';
    SELECT id FROM dbo.payments WITH (UPDLOCK, ROWLOCK) WHERE order_id = 3;
COMMIT TRANSACTION;
*/


/* -------- KỊCH BẢN DL-04: CONVERSION DEADLOCK (NÂNG KHÓA S -> X) -------- */
-- [CỬA SỔ 1] và [CỬA SỔ 2] CÙNG chạy đoạn giống nhau này -> cả 2 cùng giữ S rồi đòi X -> Báo lỗi 1205!
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT quantity FROM dbo.inventory WHERE variant_id = 1; -- Cả 2 cùng giữ khóa đọc (S)
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1; -- Cùng đòi nâng lên khóa ghi (X)
COMMIT TRANSACTION;
*/


/* -------- PHẦN B: CHỨNG MINH HẾT DEADLOCK NHỜ SẮP XẾP THỨ TỰ KHÓA -------- */
DELETE FROM dbo.cart_items WHERE cart_id IN (1, 2);
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 1, 1), (1, 2, 1); -- Khách 2: (1, 2)
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 2, 1), (2, 1, 1); -- Khách 3: (2, 1)
GO

-- [CỬA SỔ 1] và [CỬA SỔ 2] chạy đồng thời -> Thủ tục tự sắp xếp tăng dần -> Cả 2 đều thành công, không Deadlock!
/*
-- Cửa sổ 1:
EXEC dbo.usp_CreateOrder @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Khách A', @shipping_phone = N'0902000002', @shipping_address = N'TP.HCM';

-- Cửa sổ 2:
EXEC dbo.usp_CreateOrder @user_id = 3, @payment_method = N'COD',
    @shipping_name = N'Khách B', @shipping_phone = N'0903000003', @shipping_address = N'TP.HCM';
*/
GO
