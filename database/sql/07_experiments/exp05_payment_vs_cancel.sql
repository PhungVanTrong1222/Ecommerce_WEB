/* ============================================================================
   TechShop Database - Thực nghiệm 5: Xung đột trên Đơn hàng & Thanh toán
     - Phần A: Double Payment (2 phiên xác nhận thanh toán song song)
     - Phần B: Race Condition giữa Xác nhận thanh toán và Hủy đơn hàng
   File: 07_experiments/exp05_payment_vs_cancel.sql
   Hướng dẫn: Mở 2 tab Session A và Session B trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

-- Kiểm tra trạng thái ban đầu của đơn ORD-00000003 (VietQR, Pending) & tồn kho variant_id = 3
SELECT id, order_number, status, payment_method FROM dbo.orders WHERE order_number = N'ORD-00000003';
SELECT id, order_id, method, status, paid_at FROM dbo.payments WHERE order_id = (SELECT id FROM dbo.orders WHERE order_number = N'ORD-00000003');
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id = 3;
GO

/* ============================================================================
   PHẦN A: DOUBLE PAYMENT (2 phiên cùng xác nhận thanh toán cho ORD-00000003)
   ============================================================================ */
-- [SESSION A] — Giữ UPDLOCK trên orders 5 giây rồi chạy SP xác nhận thanh toán
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
    WHERE order_number = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment
    @order_number          = N'ORD-00000003',
    @transaction_reference = N'VQR-20261130-DUP-A';
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang giữ khóa:
/*
EXEC dbo.usp_ConfirmPayment
    @order_number          = N'ORD-00000003',
    @transaction_reference = N'VQR-20261130-DUP-B';
*/
-- Kết quả Phần A: Phiên B chờ A xong, đọc thấy payments.status = 'Paid' -> lỗi 50013.


/* ============================================================================
   PHẦN B: XÁC NHẬN THANH TOÁN SONG SONG HỦY ĐƠN (ConfirmPayment vs CancelOrder)
   ============================================================================ */
-- Reset nhanh trước Phần B nếu vừa chạy Phần A:
/*
UPDATE dbo.orders   SET status = N'Pending' WHERE order_number = N'ORD-00000003';
UPDATE dbo.payments SET status = N'Pending', paid_at = NULL
WHERE order_id = (SELECT id FROM dbo.orders WHERE order_number = N'ORD-00000003');
DELETE FROM dbo.payment_attempts
WHERE payment_id = (SELECT id FROM dbo.payments WHERE order_id = (SELECT id FROM dbo.orders WHERE order_number = N'ORD-00000003'));
*/

-- [SESSION A] — Admin xác nhận thanh toán VietQR
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
    WHERE order_number = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment
    @order_number          = N'ORD-00000003',
    @transaction_reference = N'VQR-20261130-EXP05';
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang giữ khóa:
-- Khách hàng (user_id = 4) gọi dbo.usp_CancelOrder hủy cùng đơn ORD-00000003
/*
EXEC dbo.usp_CancelOrder
    @order_number  = N'ORD-00000003',
    @actor_user_id = 4,
    @is_admin      = 0,
    @reason        = N'Khách bấm hủy đúng lúc Admin xác nhận thanh toán';
*/

-- Kiểm tra lại dữ liệu sau thực nghiệm:
SELECT o.order_number, o.status AS OrderStatus, p.status AS PaymentStatus, p.paid_at
FROM dbo.orders AS o
INNER JOIN dbo.payments AS p ON p.order_id = o.id
WHERE o.order_number = N'ORD-00000003';

SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id = 3;
GO
