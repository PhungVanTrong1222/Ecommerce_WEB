/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 05_triggers/trg_Orders_LogStatusChange.sql
   Mục đích: Tự động ghi lịch sử khởi tạo hoặc thay đổi trạng thái đơn hàng
             vào bảng dbo.order_status_histories (dạng set-based).
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_Orders_LogStatusChange
ON dbo.orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1. Khi tạo đơn hàng mới (INSERT)
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.order_status_histories
            (order_id, actor_user_id, from_status, to_status, action, reason, created_at)
        SELECT
            i.id,
            i.user_id,
            NULL,
            i.status,
            N'order_created',
            N'Khởi tạo đơn hàng mới',
            SYSUTCDATETIME()
        FROM inserted AS i;

        RETURN;
    END

    -- 2. Khi cập nhật trạng thái đơn hàng (UPDATE có thay đổi cột status)
    IF UPDATE(status)
    BEGIN
        INSERT INTO dbo.order_status_histories
            (order_id, actor_user_id, from_status, to_status, action, reason, created_at)
        SELECT
            i.id,
            NULL,
            d.status,
            i.status,
            CASE WHEN i.status = N'Cancelled' THEN N'order_cancelled' ELSE N'status_updated' END,
            CASE WHEN i.status = N'Cancelled' THEN i.note ELSE N'Chuyển trạng thái đơn hàng' END,
            SYSUTCDATETIME()
        FROM inserted AS i
        INNER JOIN deleted AS d ON d.id = i.id
        WHERE ISNULL(d.status, N'') <> ISNULL(i.status, N'');
    END
END;
GO
