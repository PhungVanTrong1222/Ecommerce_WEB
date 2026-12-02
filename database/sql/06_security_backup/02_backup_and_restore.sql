/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 06_security_backup/02_backup_and_restore.sql
   Mục đích:
     Quy trình Full Backup, Restore sang TechShopDB_RestoreTest và đối chiếu
     số lượng bản ghi các bảng lõi để xác minh tính toàn vẹn bản sao lưu.
   Lưu ý: Tạo sẵn thư mục C:\SQLBackups\ (hoặc đổi đường dẫn phù hợp quyền SQL Server).
   ============================================================================ */

-- 1. Sao lưu toàn bộ cơ sở dữ liệu TechShopDB
BACKUP DATABASE TechShopDB
TO DISK = N'C:\SQLBackups\TechShopDB_Full.bak'
WITH INIT, FORMAT, STATS = 10;
GO

-- 2. Phục hồi kiểm chứng sang cơ sở dữ liệu mới TechShopDB_RestoreTest
RESTORE DATABASE TechShopDB_RestoreTest
FROM DISK = N'C:\SQLBackups\TechShopDB_Full.bak'
WITH MOVE N'TechShopDB'     TO N'C:\SQLBackups\TechShopDB_RestoreTest.mdf',
     MOVE N'TechShopDB_log' TO N'C:\SQLBackups\TechShopDB_RestoreTest_log.ldf',
     REPLACE, RECOVERY, STATS = 10;
GO

-- 3. Đối chiếu số lượng bản ghi các bảng lõi giữa TechShopDB gốc và TechShopDB_RestoreTest
SELECT N'orders'                 AS TableName,
       (SELECT COUNT(*) FROM TechShopDB.dbo.orders)                 AS OriginalRows,
       (SELECT COUNT(*) FROM TechShopDB_RestoreTest.dbo.orders)     AS RestoredRows
UNION ALL
SELECT N'order_items',
       (SELECT COUNT(*) FROM TechShopDB.dbo.order_items),
       (SELECT COUNT(*) FROM TechShopDB_RestoreTest.dbo.order_items)
UNION ALL
SELECT N'payments',
       (SELECT COUNT(*) FROM TechShopDB.dbo.payments),
       (SELECT COUNT(*) FROM TechShopDB_RestoreTest.dbo.payments)
UNION ALL
SELECT N'inventory',
       (SELECT COUNT(*) FROM TechShopDB.dbo.inventory),
       (SELECT COUNT(*) FROM TechShopDB_RestoreTest.dbo.inventory);
GO
