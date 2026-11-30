/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_CancelOrder.sql
   Mục đích:
     Hủy đơn hàng hợp lệ, cập nhật Payments sang Cancelled và hoàn trả tồn kho
     đúng 1 lần theo thứ tự VariantId ASC.
   Lock Ordering: Orders -> Payments -> Inventory (VariantId ASC).
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CancelOrder
    @OrderNumber NVARCHAR(20),
    @ActorUserId BIGINT,
    @IsAdmin     BIT           = 0,
    @Reason      NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now           DATETIME2(6) = SYSUTCDATETIME();
    DECLARE @OrderId       BIGINT;
    DECLARE @OrderOwnerId  BIGINT;
    DECLARE @OrderStatus   NVARCHAR(30);
    DECLARE @PaymentId     BIGINT;
    DECLARE @PaymentStatus NVARCHAR(20);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Khóa Orders TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT
            @OrderId      = OrderId,
            @OrderOwnerId = UserId,
            @OrderStatus  = Status
        FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
        WHERE OrderNumber = @OrderNumber;

        IF @OrderId IS NULL
            THROW 50020, N'Không tìm thấy đơn hàng cần hủy.', 1;

        IF @IsAdmin = 0 AND @OrderOwnerId <> @ActorUserId
            THROW 50021, N'Bạn không có quyền hủy đơn hàng của người dùng khác.', 1;

        IF @OrderStatus IN (N'Shipped', N'Delivered', N'Cancelled')
            THROW 50022, N'Đơn hàng ở trạng thái hiện tại không thể hủy.', 1;

        IF @IsAdmin = 0 AND @OrderStatus <> N'Pending'
            THROW 50023, N'Khách hàng chỉ được tự hủy đơn hàng ở trạng thái Pending.', 1;

        -- 2. Khóa Payments SAU (UPDLOCK, ROWLOCK)
        SELECT @PaymentId = PaymentId, @PaymentStatus = Status
        FROM dbo.Payments WITH (UPDLOCK, ROWLOCK)
        WHERE OrderId = @OrderId;

        IF @IsAdmin = 0 AND @PaymentStatus = N'Paid'
            THROW 50024, N'Đơn hàng đã thanh toán không thể tự hủy.', 1;

        -- 3. Cập nhật Orders -> Cancelled (Trigger tự ghi OrderStatusHistories)
        UPDATE dbo.Orders
        SET Status    = N'Cancelled',
            Note      = COALESCE(@Reason, CASE WHEN @IsAdmin = 1 THEN N'Admin hủy đơn hàng' ELSE N'Khách hàng tự hủy đơn' END),
            UpdatedAt = @Now
        WHERE OrderId = @OrderId;

        -- 4. Cập nhật Payments -> Cancelled nếu chưa Paid
        IF @PaymentId IS NOT NULL AND @PaymentStatus <> N'Paid'
        BEGIN
            UPDATE dbo.Payments
            SET Status    = N'Cancelled',
                UpdatedAt = @Now
            WHERE PaymentId = @PaymentId;
        END

        -- 5. Hoàn tồn kho theo thứ tự VariantId ASC (chống Deadlock với usp_CreateOrder)
        DECLARE @RestockItems TABLE (
            RowNum    INT    IDENTITY(1,1) PRIMARY KEY,
            VariantId BIGINT NOT NULL,
            Quantity  INT    NOT NULL
        );

        INSERT INTO @RestockItems (VariantId, Quantity)
        SELECT VariantId, SUM(Quantity)
        FROM dbo.OrderItems
        WHERE OrderId = @OrderId AND VariantId IS NOT NULL
        GROUP BY VariantId
        ORDER BY VariantId ASC;

        DECLARE @MaxRow INT = ISNULL((SELECT MAX(RowNum) FROM @RestockItems), 0);
        DECLARE @CurRow INT = 1;
        DECLARE @CurVariantId BIGINT;
        DECLARE @CurQty INT;

        WHILE @CurRow <= @MaxRow
        BEGIN
            SELECT @CurVariantId = VariantId, @CurQty = Quantity
            FROM @RestockItems
            WHERE RowNum = @CurRow;

            UPDATE dbo.Inventory
            SET Quantity  = Quantity + @CurQty,
                UpdatedAt = @Now
            WHERE VariantId = @CurVariantId;

            SET @CurRow += 1;
        END

        COMMIT TRANSACTION;

        SELECT
            @OrderId     AS OrderId,
            @OrderNumber AS OrderNumber,
            N'Cancelled' AS OrderStatus,
            @Now         AS CancelledAt;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
