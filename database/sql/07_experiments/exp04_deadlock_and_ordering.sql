/* ============================================================================
   TechShop Database - Thực nghiệm 4: Phân tích & Tái hiện 4 kịch bản Deadlock
   (Error 1205) và Chứng minh khắc phục bằng Lock Ordering + UPDLOCK
   File: 07_experiments/exp04_deadlock_and_ordering.sql
   Hướng dẫn: Mở 2 tab Session A và Session B trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

UPDATE dbo.Inventory SET Quantity = 10, UpdatedAt = SYSUTCDATETIME() WHERE VariantId IN (1, 2);
GO

/* ============================================================================
   KỊCH BẢN DL-01: KHÓA CHÉO NHIỀU DÒNG TRÊN INVENTORY (CreateOrder vs CreateOrder)
   Session A: Variant 1 -> Variant 2 | Session B: Variant 2 -> Variant 1
   ============================================================================ */
-- [SESSION A] — Chạy trước:
/*
BEGIN TRANSACTION;
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 2;
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong vòng 5 giây sau Session A:
/*
BEGIN TRANSACTION;
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 1;
COMMIT TRANSACTION;
*/
-- Kết quả DL-01: Một trong hai phiên bị rollback với lỗi Msg 1205 (Deadlock Victim).


/* ============================================================================
   KỊCH BẢN DL-02: KHÓA CHÉO TRÊN INVENTORY GIỮA ĐẶT HÀNG VÀ HỦY ĐƠN
   (CreateOrder trừ kho V1 -> V2 vs. CancelOrder hoàn kho ngược V2 -> V1)
   ============================================================================ */
-- [SESSION A - Đặt hàng trừ kho V1 -> V2]:
/*
BEGIN TRANSACTION;
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 2;
COMMIT TRANSACTION;
*/

-- [SESSION B - Hủy đơn hoàn kho ngược V2 -> V1 nếu không sắp xếp VariantId ASC]:
/*
BEGIN TRANSACTION;
    UPDATE dbo.Inventory SET Quantity = Quantity + 1 WHERE VariantId = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity + 1 WHERE VariantId = 1;
COMMIT TRANSACTION;
*/
-- Kết quả DL-02: Tái hiện Msg 1205 do thứ tự khóa ngược giữa trừ kho và hoàn kho.


/* ============================================================================
   KỊCH BẢN DL-03: KHÓA CHÉO KHÁC BẢNG ORDERS <-> PAYMENTS
   (ConfirmPayment khóa Payments -> Orders vs. CancelOrder khóa Orders -> Payments)
   ============================================================================ */
-- [SESSION A - Mô phỏng ConfirmPayment khóa Payments TRƯỚC rồi mới khóa Orders]:
/*
BEGIN TRANSACTION;
    SELECT PaymentId FROM dbo.Payments WITH (UPDLOCK, ROWLOCK)
    WHERE OrderId = (SELECT OrderId FROM dbo.Orders WHERE OrderNumber = N'ORD-00000003');
    WAITFOR DELAY '00:00:05';
    SELECT OrderId FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
    WHERE OrderNumber = N'ORD-00000003';
COMMIT TRANSACTION;
*/

-- [SESSION B - Mô phỏng CancelOrder khóa Orders TRƯỚC rồi mới khóa Payments]:
/*
BEGIN TRANSACTION;
    SELECT OrderId FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
    WHERE OrderNumber = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
    SELECT PaymentId FROM dbo.Payments WITH (UPDLOCK, ROWLOCK)
    WHERE OrderId = (SELECT OrderId FROM dbo.Orders WHERE OrderNumber = N'ORD-00000003');
COMMIT TRANSACTION;
*/
-- Kết quả DL-03: Tái hiện Msg 1205 do ngược thứ tự khóa 2 bảng Orders và Payments.


/* ============================================================================
   KỊCH BẢN DL-04: CONVERSION DEADLOCK (Nâng cấp khóa S -> X dưới REPEATABLE READ)
   Hai phiên cùng giữ khóa S trên cùng dòng Orders/Inventory rồi cùng đòi nâng lên X
   ============================================================================ */
-- [SESSION A]:
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT Quantity FROM dbo.Inventory WHERE VariantId = 1; -- Giữ S lock đến hết TX
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 1; -- Đòi nâng S -> X
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang WAITFOR DELAY:
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT Quantity FROM dbo.Inventory WHERE VariantId = 1; -- Cùng giữ S lock (S tương thích S)
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Inventory SET Quantity = Quantity - 1 WHERE VariantId = 1; -- Đòi nâng S -> X -> DEADLOCK!
COMMIT TRANSACTION;
*/
-- Kết quả DL-04: Tái hiện Conversion Deadlock (Msg 1205).


/* ============================================================================
   PHẦN B: KIỂM CHỨNG KHẮC PHỤC BẰNG LOCK ORDERING (ORDER BY VariantId ASC)
   ============================================================================ */
DELETE FROM dbo.CartItems WHERE UserId IN (2, 3);
-- Khách A thêm theo thứ tự 1 -> 2; Khách B thêm ngược thứ tự 2 -> 1
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (2, 1, 1), (2, 2, 1);
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (3, 2, 1), (3, 1, 1);
GO

-- [SESSION A]
/*
EXEC dbo.usp_CreateOrder
    @UserId = 2, @PaymentMethod = N'COD',
    @ShippingName = N'Khách A', @ShippingPhone = N'0902000002',
    @ShippingAddress = N'TP.HCM', @ShippingFee = 0;
*/

-- [SESSION B] — Chạy song song với Session A:
/*
EXEC dbo.usp_CreateOrder
    @UserId = 3, @PaymentMethod = N'COD',
    @ShippingName = N'Khách B', @ShippingPhone = N'0903000003',
    @ShippingAddress = N'TP.HCM', @ShippingFee = 0;
*/
-- Kết quả Phần B: SP tự sắp xếp ORDER BY VariantId ASC -> cả 2 phiên đều khóa
-- VariantId = 1 trước rồi mới đến VariantId = 2 -> KHÔNG xảy ra Deadlock.
GO
