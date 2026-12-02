/* ============================================================================
   TechShop Database - Thực nghiệm 2: Lost Update (Overselling) & Atomic Update
   File: 07_experiments/exp02_lost_update_oversell.sql
   Hướng dẫn: Mở 2 tab song song (Session A và Session B) trên DataGrip / SSMS.
   ============================================================================ */

USE TechShopDB;
GO

-- TIỀN ĐIỀU KIỆN: Đặt tồn kho variant_id = 2 về đúng 1 chiếc
UPDATE dbo.inventory SET quantity = 1, updated_at = SYSUTCDATETIME() WHERE variant_id = 2;
SELECT variant_id, quantity FROM dbo.inventory WHERE variant_id = 2;
GO

/* ============================================================================
   PHẦN A: TÁI HIỆN LOST UPDATE (Đọc bằng SELECT trước rồi mới UPDATE)
   ============================================================================ */
-- [SESSION A] — Chạy t1 & t2 trước:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    DECLARE @qty_a INT;
    SELECT @qty_a = quantity FROM dbo.inventory WHERE variant_id = 2; -- t2: đọc được 1
    SELECT N'Session A read' AS Step, @qty_a AS QtyRead;
    -- (Dừng ở đây -> chuyển Session B chạy t3 -> xong quay lại chạy t4 bên dưới)
    UPDATE dbo.inventory SET quantity = @qty_a - 1 WHERE variant_id = 2; -- t4: ghi 0
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy t3 ngay sau khi A chạy t2:
/*
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    DECLARE @qty_b INT;
    SELECT @qty_b = quantity FROM dbo.inventory WHERE variant_id = 2; -- t3: cũng đọc được 1!
    SELECT N'Session B read' AS Step, @qty_b AS QtyRead;
    -- (Chờ A COMMIT ở t4 rồi chạy tiếp t5)
    UPDATE dbo.inventory SET quantity = @qty_b - 1 WHERE variant_id = 2; -- t5: ghi đè 0 (Overselling!)
COMMIT TRANSACTION;
*/

/* ============================================================================
   PHẦN B: KHẮC PHỤC BẰNG ATOMIC UPDATE (trong dbo.usp_CreateOrder)
   ============================================================================ */
UPDATE dbo.inventory SET quantity = 1, updated_at = SYSUTCDATETIME() WHERE variant_id = 2;
DELETE FROM dbo.cart_items WHERE cart_id = 2;
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 2, 1);
GO

-- [SESSION A] — Trừ kho nguyên tử và giữ khóa 5 giây để quan sát Blocking qua DMV
/*
BEGIN TRANSACTION;
    UPDATE dbo.inventory
    SET quantity = quantity - 1, updated_at = SYSUTCDATETIME()
    WHERE variant_id = 2 AND quantity >= 1;
    SELECT N'Session A affected' AS Step, @@ROWCOUNT AS RowsUpdated; -- = 1
    WAITFOR DELAY '00:00:05';
COMMIT TRANSACTION;
*/

-- [SESSION B] — Chạy NGAY trong lúc Session A đang WAITFOR DELAY:
/*
EXEC dbo.usp_CreateOrder
    @user_id = 3, @payment_method = N'COD',
    @shipping_name = N'Lê Hoàng Nam', @shipping_phone = N'0903000003',
    @shipping_address = N'45 Võ Văn Tần, Quận 3, TP.HCM',
    @shipping_fee = 0;
-- Kết quả: B bị BLOCK chờ A COMMIT, sau đó quantity = 0 -> báo lỗi 50007 (hết tồn kho).
*/

-- [TAB 3 - DMV QUAN SÁT LOCK & BLOCKING TRONG LÚC A ĐANG DELAY]
/*
SELECT session_id, blocking_session_id, wait_type, wait_time
FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;

SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks WHERE resource_database_id = DB_ID(N'TechShopDB');
*/
GO
