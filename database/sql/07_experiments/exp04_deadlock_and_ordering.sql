/* ============================================================================
   TechShop Database - Thực nghiệm 4: Phân tích & Tái hiện 4 kịch bản Deadlock
   (Error 1205) và Chứng minh khắc phục bằng Lock Ordering + UPDLOCK
   File: 07_experiments/exp04_deadlock_and_ordering.sql
   Hướng dẫn: Mở 2 tab Session A và Session B trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

UPDATE dbo.inventory SET quantity = 10, updated_at = SYSUTCDATETIME() WHERE variant_id IN (1, 2);
GO

/* ============================================================================
   KỊCH BẢN DL-01: KHÓA CHÉO NHIỀU DÒNG TRÊN INVENTORY (CreateOrder vs CreateOrder)
   ============================================================================ */
-- [SESSION A] — Chạy trước:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong vòng 5 giây sau Session A:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
COMMIT TRANSACTION;
*/


/* ============================================================================
   KỊCH BẢN DL-02: KHÓA CHÉO TRÊN INVENTORY GIỮA ĐẶT HÀNG VÀ HỦY ĐƠN
   ============================================================================ */
-- [SESSION A - Đặt hàng trừ kho V1 -> V2]:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 2;
COMMIT TRANSACTION;
*/

-- [SESSION B - Hủy đơn hoàn kho ngược V2 -> V1 nếu không sắp xếp variant_id ASC]:
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory SET quantity = quantity + 1 WHERE variant_id = 2;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity + 1 WHERE variant_id = 1;
COMMIT TRANSACTION;
*/


/* ============================================================================
   KỊCH BẢN DL-03: KHÓA CHÉO KHÁC BẢNG ORDERS <-> PAYMENTS
   ============================================================================ */
-- [SESSION A - Mô phỏng ConfirmPayment khóa payments TRƯỚC rồi mới khóa orders]:
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
    WHERE order_id = (SELECT id FROM dbo.orders WHERE order_number = N'ORD-00000003');
    WAITFOR DELAY '00:00:05';
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
    WHERE order_number = N'ORD-00000003';
COMMIT TRANSACTION;
*/

-- [SESSION B - Mô phỏng CancelOrder khóa orders TRƯỚC rồi mới khóa payments]:
/*
BEGIN TRANSACTION;
    SELECT id FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
    WHERE order_number = N'ORD-00000003';
    WAITFOR DELAY '00:00:05';
    SELECT id FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
    WHERE order_id = (SELECT id FROM dbo.orders WHERE order_number = N'ORD-00000003');
COMMIT TRANSACTION;
*/


/* ============================================================================
   KỊCH BẢN DL-04: CONVERSION DEADLOCK (Nâng cấp khóa S -> X dưới REPEATABLE READ)
   ============================================================================ */
-- [SESSION A]:
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT quantity FROM dbo.inventory WHERE variant_id = 1; -- Giữ S lock đến hết TX
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1; -- Đòi nâng S -> X
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang WAITFOR DELAY:
/*
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRANSACTION;
    SELECT quantity FROM dbo.inventory WHERE variant_id = 1; -- Cùng giữ S lock
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.inventory SET quantity = quantity - 1 WHERE variant_id = 1; -- Đòi nâng S -> X -> Msg 1205!
COMMIT TRANSACTION;
*/


/* ============================================================================
   PHẦN B: KIỂM CHỨNG KHẮC PHỤC BẰNG LOCK ORDERING (ORDER BY variant_id ASC)
   ============================================================================ */
DELETE FROM dbo.cart_items WHERE cart_id IN (1, 2);
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 1, 1), (1, 2, 1);
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 2, 1), (2, 1, 1);
GO

-- [SESSION A]
/*
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Khách A', @shipping_phone = N'0902000002',
    @shipping_address = N'TP.HCM', @shipping_fee = 0;
*/

-- [SESSION B] — Chạy song song với Session A:
/*
EXEC dbo.usp_CreateOrder
    @user_id = 3, @payment_method = N'COD',
    @shipping_name = N'Khách B', @shipping_phone = N'0903000003',
    @shipping_address = N'TP.HCM', @shipping_fee = 0;
*/
GO
