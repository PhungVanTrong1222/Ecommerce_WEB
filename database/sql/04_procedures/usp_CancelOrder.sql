/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_CancelOrder.sql
   Mục đích:
     Hủy đơn hàng hợp lệ, cập nhật dbo.payments sang Cancelled và hoàn trả
     tồn kho dbo.inventory đúng 1 lần theo thứ tự variant_id ASC.
   Lock Ordering: dbo.orders -> dbo.payments -> dbo.inventory (variant_id ASC).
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
    SET XACT_ABORT ON;

    DECLARE @now            DATETIME2(6) = SYSUTCDATETIME();
    DECLARE @order_id       BIGINT;
    DECLARE @order_owner_id BIGINT;
    DECLARE @order_status   NVARCHAR(30);
    DECLARE @payment_id     BIGINT;
    DECLARE @payment_status NVARCHAR(20);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Khóa dbo.orders TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT
            @order_id       = id,
            @order_owner_id = user_id,
            @order_status   = status
        FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
        WHERE order_number = @order_number;

        IF @order_id IS NULL
            THROW 50020, N'Không tìm thấy đơn hàng cần hủy.', 1;

        IF @is_admin = 0 AND @order_owner_id <> @actor_user_id
            THROW 50021, N'Bạn không có quyền hủy đơn hàng của người dùng khác.', 1;

        IF @order_status NOT IN (N'Pending', N'Confirmed', N'Processing')
            THROW 50022, N'Đơn hàng ở trạng thái hiện tại không thể hủy.', 1;

        IF @is_admin = 0 AND @order_status <> N'Pending'
            THROW 50023, N'Khách hàng chỉ được tự hủy đơn hàng ở trạng thái Pending.', 1;

        -- 2. Khóa dbo.payments SAU (UPDLOCK, ROWLOCK)
        SELECT
            @payment_id     = id,
            @payment_status = status
        FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
        WHERE order_id = @order_id;

        IF @is_admin = 0 AND @payment_status = N'Paid'
            THROW 50024, N'Khách hàng không thể tự hủy đơn hàng đã thanh toán.', 1;

        -- 3. Cập nhật trạng thái dbo.orders -> Cancelled (Trigger tự ghi lịch sử)
        UPDATE dbo.orders
        SET status     = N'Cancelled',
            note       = CASE
                             WHEN NULLIF(LTRIM(RTRIM(@reason)), N'') IS NOT NULL
                                 THEN ISNULL(note + N' | ', N'') + N'Lý do hủy: ' + LTRIM(RTRIM(@reason))
                             ELSE note
                         END,
            updated_at = @now
        WHERE id = @order_id;

        -- 4. Cập nhật dbo.payments và dbo.payment_attempts chưa hoàn tất sang Cancelled
        IF @payment_id IS NOT NULL AND @payment_status IN (N'Pending', N'Processing', N'Failed')
        BEGIN
            UPDATE dbo.payments
            SET status     = N'Cancelled',
                updated_at = @now
            WHERE id = @payment_id;

            UPDATE dbo.payment_attempts
            SET status     = N'Cancelled',
                updated_at = @now
            WHERE payment_id = @payment_id
              AND status IN (N'Pending', N'Processing');
        END

        -- 5. Hoàn trả tồn kho theo thứ tự variant_id ASC (Lock Ordering chống Deadlock DL-02)
        DECLARE @restore_items TABLE (
            seq_no     INT    IDENTITY(1,1) PRIMARY KEY,
            variant_id BIGINT NOT NULL,
            quantity   INT    NOT NULL
        );

        INSERT INTO @restore_items (variant_id, quantity)
        SELECT variant_id, SUM(quantity)
        FROM dbo.order_items
        WHERE order_id   = @order_id
          AND variant_id IS NOT NULL
        GROUP BY variant_id
        ORDER BY variant_id ASC;

        DECLARE @idx        INT = 1;
        DECLARE @max_idx    INT = (SELECT COUNT(*) FROM @restore_items);
        DECLARE @cur_var_id BIGINT;
        DECLARE @cur_qty    INT;

        WHILE @idx <= @max_idx
        BEGIN
            SELECT @cur_var_id = variant_id, @cur_qty = quantity
            FROM @restore_items
            WHERE seq_no = @idx;

            UPDATE dbo.inventory
            SET quantity   = quantity + @cur_qty,
                updated_at = @now
            WHERE variant_id = @cur_var_id;

            SET @idx += 1;
        END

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
