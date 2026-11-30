/* ============================================================================
   TechShop Database - Thực nghiệm 2: Lost Update (Overselling) & Atomic Update
   File: 07_experiments/exp02_lost_update_oversell.sql
   Hướng dẫn: Mở 2 tab song song (Session A và Session B) trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

-- TIỀN ĐIỀU KIỆN: Đặt tồn kho VariantId = 2 về đúng 1 chiếc
UPDATE dbo.Inventory SET Quantity = 1, UpdatedAt = SYSUTCDATETIME() WHERE VariantId = 2;
SELECT VariantId, Quantity FROM dbo.Inventory WHERE VariantId = 2;
GO

/* ============================================================================
   PHẦN A: TÁI HIỆN LOST UPDATE (Đọc bằng SELECT trước rồi mới UPDATE)
   ============================================================================ */
-- [SESSION A] — Chạy t1 & t2 trước:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    DECLARE @QtyA INT;
    SELECT @QtyA = Quantity FROM dbo.Inventory WHERE VariantId = 2; -- t2: đọc được 1
    SELECT N'Session A read' AS Step, @QtyA AS QtyRead;
    -- (Dừng ở đây -> chuyển Session B chạy t3 -> xong quay lại chạy t4 bên dưới)
    UPDATE dbo.Inventory SET Quantity = @QtyA - 1 WHERE VariantId = 2; -- t4: ghi 0
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy t3 ngay sau khi A chạy t2:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    DECLARE @QtyB INT;
    SELECT @QtyB = Quantity FROM dbo.Inventory WHERE VariantId = 2; -- t3: cũng đọc được 1!
    SELECT N'Session B read' AS Step, @QtyB AS QtyRead;
    -- (Chờ A COMMIT ở t4 rồi chạy tiếp t5)
    UPDATE dbo.Inventory SET Quantity = @QtyB - 1 WHERE VariantId = 2; -- t5: ghi đè 0 (Overselling!)
COMMIT TRANSACTION;
*/

/* ============================================================================
   PHẦN B: KHẮC PHỤC BẰNG ATOMIC UPDATE (trong dbo.usp_CreateOrder)
   ============================================================================ */
UPDATE dbo.Inventory SET Quantity = 1, UpdatedAt = SYSUTCDATETIME() WHERE VariantId = 2;
DELETE FROM dbo.CartItems WHERE UserId = 3;
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (3, 2, 1);
GO

-- [SESSION A] — Trừ kho nguyên tử và giữ khóa 5 giây để dễ quan sát Blocking bằng DMV
/*
BEGIN TRANSACTION;
    UPDATE dbo.Inventory
    SET Quantity = Quantity - 1, UpdatedAt = SYSUTCDATETIME()
    WHERE VariantId = 2 AND Quantity >= 1;
    SELECT N'Session A affected' AS Step, @@ROWCOUNT AS RowsUpdated; -- = 1
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang WAITFOR DELAY:
/*
EXEC dbo.usp_CreateOrder
    @UserId = 3, @PaymentMethod = N'COD',
    @ShippingName = N'Lê Hoàng Nam', @ShippingPhone = N'0903000003',
    @ShippingAddress = N'45 Võ Văn Tần, Quận 3, TP.HCM',
    @ShippingFee = 0;
-- Kết quả: B bị BLOCK chờ A COMMIT, sau đó Quantity = 0 -> báo lỗi 50007 (hết tồn kho).
*/

-- [TAB 3 - DMV QUAN SÁT LOCK & BLOCKING TRONG LÚC A ĐANG DELAY]
/*
SELECT session_id, blocking_session_id, wait_type, wait_time
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks WHERE resource_database_id = DB_ID(N'TechShopDB');
*/
GO
