/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 06_security_backup/02_backup_and_restore.sql
   Mục đích: Minh họa quy trình Full Backup và Restore cơ bản trên SQL Server.
   Lưu ý: Tạo trước thư mục C:\SQLBackups\ (hoặc đổi đường dẫn phù hợp máy bạn).
   ============================================================================ */

USE master;
GO

-- 1. Sao lưu toàn bộ cơ sở dữ liệu (Full Backup)
BACKUP DATABASE TechShopDB
TO DISK = N'C:\SQLBackups\TechShopDB_Full.bak'
WITH INIT, FORMAT, STATS = 10,
     NAME = N'TechShopDB - Full Backup';
GO

-- 2. Phục hồi cơ sở dữ liệu khi xảy ra sự cố (Restore sang bản kiểm chứng)
RESTORE DATABASE TechShopDB_RestoreTest
FROM DISK = N'C:\SQLBackups\TechShopDB_Full.bak'
WITH
    MOVE N'TechShopDB'     TO N'C:\SQLBackups\TechShopDB_RestoreTest.mdf',
    MOVE N'TechShopDB_log' TO N'C:\SQLBackups\TechShopDB_RestoreTest_log.ldf',
    REPLACE, RECOVERY, STATS = 10;
GO

-- 3. Đối chiếu dữ liệu sau khi phục hồi
SELECT N'Orders' AS TableName, COUNT(*) AS RowCountAfterRestore FROM TechShopDB_RestoreTest.dbo.Orders
UNION ALL
SELECT N'Payments', COUNT(*) FROM TechShopDB_RestoreTest.dbo.Payments
UNION ALL
SELECT N'Inventory', COUNT(*) FROM TechShopDB_RestoreTest.dbo.Inventory;
GO
