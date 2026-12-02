/* ============================================================================
   Trigger tự động ghi lịch sử trạng thái đơn hàng (dbo.trg_Orders_LogStatusChange)
   - Khi thêm đơn mới (INSERT): ghi nhận trạng thái khởi tạo (NULL -> Pending).
   - Khi sửa trạng thái (UPDATE): chỉ ghi nhận nếu cột status thực sự thay đổi.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER TRIGGER dbo.trg_Orders_LogStatusChange
ON dbo.orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Trường hợp 1: Tạo đơn hàng mới
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.order_status_histories
            (order_id, actor_user_id, from_status, to_status, action, reason, created_at)
        SELECT
            id, user_id, NULL, status, N'order_created', N'Khởi tạo đơn hàng mới', SYSUTCDATETIME()
        FROM inserted;
        RETURN;
    END

    -- Trường hợp 2: Thay đổi trạng thái đơn hàng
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
            N'Chuyển trạng thái đơn hàng',
            SYSUTCDATETIME()
        FROM inserted AS i
        INNER JOIN deleted AS d ON d.id = i.id
        WHERE d.status <> i.status;
    END
END;
GO
