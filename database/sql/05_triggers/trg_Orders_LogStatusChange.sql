/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 05_triggers/trg_Orders_LogStatusChange.sql
   Mục đích: Tự động ghi Audit Log vào OrderStatusHistories mỗi khi Orders
             được INSERT mới hoặc UPDATE thay đổi cột Status.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_Orders_LogStatusChange
ON dbo.Orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Trường hợp 1: Đơn hàng mới được tạo (INSERT)
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.OrderStatusHistories (OrderId, FromStatus, ToStatus, Note, ChangedAt)
        SELECT
            i.OrderId,
            NULL,
            i.Status,
            N'Khởi tạo đơn hàng mới',
            SYSUTCDATETIME()
        FROM inserted AS i;
        RETURN;
    END

    -- Trường hợp 2: Cập nhật đơn hàng có thay đổi cột Status (UPDATE)
    IF UPDATE(Status)
    BEGIN
        INSERT INTO dbo.OrderStatusHistories (OrderId, FromStatus, ToStatus, Note, ChangedAt)
        SELECT
            i.OrderId,
            d.Status,
            i.Status,
            i.Note,
            SYSUTCDATETIME()
        FROM inserted AS i
        INNER JOIN deleted AS d ON d.OrderId = i.OrderId
        WHERE i.Status <> d.Status;
    END
END;
GO
