/* ============================================================================
   Thủ tục hủy đơn hàng và hoàn trả tồn kho (dbo.usp_CancelOrder)
   - Thứ tự khóa thống nhất: orders -> payments -> inventory (variant_id tăng dần)
     để chống xung đột với xác nhận thanh toán và chống Deadlock.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CancelOrder
    @order_number  NVARCHAR(20),
    @actor_user_id BIGINT,
    @is_admin      BIT           = 0,
    @reason        NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @now            DATETIME2(6) = SYSUTCDATETIME();
    DECLARE @order_id       BIGINT;
    DECLARE @order_owner_id BIGINT;
    DECLARE @order_status   NVARCHAR(30);
    DECLARE @payment_id     BIGINT;
    DECLARE @payment_status NVARCHAR(20);
    DECLARE @vid            BIGINT;
    DECLARE @qty            INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Bước 1: Khóa dòng đơn hàng TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT @order_id = id, @order_owner_id = user_id, @order_status = status
        FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
        WHERE order_number = @order_number;

        IF @order_id IS NULL
            THROW 50020, N'Không tìm thấy đơn hàng cần hủy.', 1;

        -- Bước 2: Kiểm tra quyền và trạng thái được phép hủy
        IF @is_admin = 0 AND @order_owner_id <> @actor_user_id
            THROW 50021, N'Bạn không có quyền hủy đơn hàng này.', 1;

        IF @order_status NOT IN (N'Pending', N'Confirmed', N'Processing')
            THROW 50022, N'Đơn hàng ở trạng thái hiện tại không thể hủy.', 1;

        IF @is_admin = 0 AND @order_status <> N'Pending'
            THROW 50023, N'Khách hàng chỉ được tự hủy đơn đang chờ xác nhận.', 1;

        -- Bước 3: Khóa dòng thanh toán SAU (UPDLOCK, ROWLOCK)
        SELECT @payment_id = id, @payment_status = status
        FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
        WHERE order_id = @order_id;

        IF @is_admin = 0 AND @payment_status = N'Paid'
            THROW 50024, N'Khách hàng không thể tự hủy đơn đã thanh toán.', 1;

        -- Bước 4: Cập nhật đơn hàng & thanh toán sang Cancelled (Trigger tự ghi lịch sử)
        UPDATE dbo.orders
        SET status     = N'Cancelled',
            note       = CASE WHEN @reason IS NOT NULL THEN ISNULL(note + N' | ', N'') + @reason ELSE note END,
            updated_at = @now
        WHERE id = @order_id;

        IF @payment_id IS NOT NULL AND @payment_status IN (N'Pending', N'Processing', N'Failed')
        BEGIN
            UPDATE dbo.payments
            SET status = N'Cancelled', updated_at = @now
            WHERE id = @payment_id;

            UPDATE dbo.payment_attempts
            SET status = N'Cancelled', updated_at = @now
            WHERE payment_id = @payment_id AND status IN (N'Pending', N'Processing');
        END

        -- Bước 5: Hoàn trả tồn kho theo thứ tự variant_id tăng dần (chống Deadlock)
        DECLARE cur_restore CURSOR LOCAL FAST_FORWARD FOR
            SELECT variant_id, SUM(quantity)
            FROM dbo.order_items
            WHERE order_id = @order_id AND variant_id IS NOT NULL
            GROUP BY variant_id
            ORDER BY variant_id ASC;

        OPEN cur_restore;
        FETCH NEXT FROM cur_restore INTO @vid, @qty;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            UPDATE dbo.inventory
            SET quantity = quantity + @qty, updated_at = @now
            WHERE variant_id = @vid;

            FETCH NEXT FROM cur_restore INTO @vid, @qty;
        END

        CLOSE cur_restore;
        DEALLOCATE cur_restore;

        COMMIT TRANSACTION;

        SELECT
            @order_id     AS OrderId,
            @order_number AS OrderNumber,
            @order_status AS PreviousStatus,
            N'Cancelled'  AS OrderStatus,
            @now          AS CancelledAt;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
