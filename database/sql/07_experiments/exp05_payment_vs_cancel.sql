/* ============================================================================
   THỰC NGHIỆM 5: XUNG ĐỘT THANH TOÁN TRÙNG & XÁC NHẬN THANH TOÁN VS HỦY ĐƠN
   Mở 2 cửa sổ truy vấn (Cửa sổ 1 và Cửa sổ 2) chạy trên cùng đơn ORD-00000003.
   ============================================================================ */

USE TechShopDB;
GO

/* -------- PHẦN A: 2 PHIÊN CÙNG XÁC NHẬN THANH TOÁN (DOUBLE PAYMENT) -------- */
-- [CỬA SỔ 1] Giữ khóa dòng đơn hàng 5 giây rồi xác nhận thanh toán:
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK) WHERE order_number = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment @order_number = N'ORD-00000003', @transaction_reference = N'VQR-DUP-01';
*/

-- [CỬA SỔ 2] Chạy NGAY trong lúc Cửa sổ 1 đang giữ khóa:
/*
EXEC dbo.usp_ConfirmPayment @order_number = N'ORD-00000003', @transaction_reference = N'VQR-DUP-02';
-- Kết quả: Phải chờ Cửa sổ 1 xong, thấy đơn đã Paid -> bị chặn bằng lỗi 50013!
*/


/* -------- PHẦN B: ADMIN XÁC NHẬN THANH TOÁN CÙNG LÚC KHÁCH HỦY ĐƠN -------- */
-- Đưa đơn ORD-00000003 về lại trạng thái Pending nếu vừa chạy Phần A:
/*
UPDATE dbo.orders   SET status = N'Pending' WHERE order_number = N'ORD-00000003';
UPDATE dbo.payments SET status = N'Pending', paid_at = NULL WHERE order_id = 3;
DELETE FROM dbo.payment_attempts WHERE payment_id = (SELECT id FROM dbo.payments WHERE order_id = 3);
*/

-- [CỬA SỔ 1] Admin giữ khóa và xác nhận thanh toán:
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK) WHERE order_number = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment @order_number = N'ORD-00000003', @transaction_reference = N'VQR-EXP05';
*/

-- [CỬA SỔ 2] Khách (user_id = 4) bấm hủy đơn ngay trong lúc Admin đang xử lý:
/*
EXEC dbo.usp_CancelOrder @order_number = N'ORD-00000003', @actor_user_id = 4, @is_admin = 0, @reason = N'Đổi ý';
-- Kết quả: Không Deadlock; Cửa sổ 2 chờ xong thấy đơn đã Confirmed/Paid -> bị từ chối (50023/50024), tồn kho không bị hoàn sai!
*/
GO
