/* ============================================================================
   TechShop Database - Thực nghiệm 5: Xung đột trên Đơn hàng & Thanh toán
     - Phần A: Double Payment (2 phiên xác nhận thanh toán song song)
     - Phần B: Race Condition giữa Xác nhận thanh toán và Hủy đơn hàng
   File: 07_experiments/exp05_payment_vs_cancel.sql
   Hướng dẫn: Mở 2 tab Session A và Session B trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

-- Kiểm tra trạng thái ban đầu của đơn ORD-00000003 (VietQR, Pending) & tồn kho Variant 3
SELECT OrderId, OrderNumber, Status, PaymentMethod FROM dbo.Orders WHERE OrderNumber = N'ORD-00000003';
SELECT PaymentId, OrderId, Method, Status, PaidAt FROM dbo.Payments WHERE OrderId = (SELECT OrderId FROM dbo.Orders WHERE OrderNumber = N'ORD-00000003');
SELECT VariantId, Quantity FROM dbo.Inventory WHERE VariantId = 3;
GO

/* ============================================================================
   PHẦN A: DOUBLE PAYMENT (2 phiên cùng xác nhận thanh toán cho ORD-00000003)
   ============================================================================ */
-- [SESSION A] — Xác nhận thanh toán lần 1 (giữ UPDLOCK trên Orders 5 giây rồi chạy SP)
/*
BEGIN TRANSACTION;
    SELECT OrderId FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
    WHERE OrderNumber = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment
    @OrderNumber          = N'ORD-00000003',
    @TransactionReference = N'VQR-20261130-DUP-A';
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang giữ khóa:
/*
EXEC dbo.usp_ConfirmPayment
    @OrderNumber          = N'ORD-00000003',
    @TransactionReference = N'VQR-20261130-DUP-B';
*/
-- Kết quả Phần A: Nhờ WITH (UPDLOCK, ROWLOCK), phiên sau chờ phiên đầu xong,
-- đọc thấy Payments.Status = 'Paid' và bị chặn bằng mã lỗi 50013.


/* ============================================================================
   PHẦN B: XÁC NHẬN THANH TOÁN SONG SONG HỦY ĐƠN (ConfirmPayment vs CancelOrder)
   (Lưu ý: Reset ORD-00000003 về Pending trước khi chạy Phần B nếu đã chạy Phần A)
   ============================================================================ */
-- Reset nhanh (chỉ dùng cho môi trường test trước Phần B):
/*
UPDATE dbo.Orders   SET Status = N'Pending' WHERE OrderNumber = N'ORD-00000003';
UPDATE dbo.Payments SET Status = N'Pending', TransactionReference = NULL, PaidAt = NULL
WHERE OrderId = (SELECT OrderId FROM dbo.Orders WHERE OrderNumber = N'ORD-00000003');
*/

-- [SESSION A] — Admin xác nhận thanh toán VietQR
/*
BEGIN TRANSACTION;
    SELECT OrderId FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
    WHERE OrderNumber = N'ORD-00000003';
    WAITFOR DELAY '00:00:05'; -- Giữ khóa để Session B chạy vào bị BLOCK
COMMIT TRANSACTION;

EXEC dbo.usp_ConfirmPayment
    @OrderNumber          = N'ORD-00000003',
    @TransactionReference = N'VQR-20261130-EXP05';
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang giữ khóa:
-- Khách hàng (UserId = 4) gọi dbo.usp_CancelOrder hủy cùng đơn ORD-00000003
/*
EXEC dbo.usp_CancelOrder
    @OrderNumber = N'ORD-00000003',
    @ActorUserId = 4,
    @IsAdmin     = 0,
    @Reason      = N'Khách bấm hủy đúng lúc Admin xác nhận thanh toán';
*/

-- Kiểm tra lại dữ liệu sau thực nghiệm:
-- Kỳ vọng: Orders = Confirmed, Payments = Paid, tồn kho Variant 3 KHÔNG bị hoàn sai.
SELECT o.OrderNumber, o.Status AS OrderStatus, p.Status AS PaymentStatus, p.PaidAt
FROM dbo.Orders AS o
INNER JOIN dbo.Payments AS p ON p.OrderId = o.OrderId
WHERE o.OrderNumber = N'ORD-00000003';

SELECT VariantId, Quantity FROM dbo.Inventory WHERE VariantId = 3;
GO
