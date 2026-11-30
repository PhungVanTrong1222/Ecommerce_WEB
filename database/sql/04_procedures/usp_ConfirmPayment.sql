/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_ConfirmPayment.sql
   Mục đích:
     Xác nhận thanh toán (COD / VietQR), ngăn thanh toán trùng và đồng bộ
     trạng thái Orders.
   Lock Ordering: Luôn khóa Orders TRƯỚC rồi mới khóa Payments (UPDLOCK, ROWLOCK).
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConfirmPayment
    @OrderNumber          NVARCHAR(20),
    @TransactionReference NVARCHAR(100),
    @Note                 NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NULLIF(LTRIM(RTRIM(@TransactionReference)), N'') IS NULL
        THROW 50010, N'Mã tham chiếu giao dịch (TransactionReference) không được để trống.', 1;

    DECLARE @Now           DATETIME2(6) = SYSUTCDATETIME();
    DECLARE @OrderId       BIGINT;
    DECLARE @OrderStatus   NVARCHAR(30);
    DECLARE @PaymentId     BIGINT;
    DECLARE @PaymentMethod NVARCHAR(20);
    DECLARE @PaymentStatus NVARCHAR(20);
    DECLARE @PaymentAmount DECIMAL(18,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Khóa Orders TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT @OrderId = OrderId, @OrderStatus = Status
        FROM dbo.Orders WITH (UPDLOCK, ROWLOCK)
        WHERE OrderNumber = @OrderNumber;

        IF @OrderId IS NULL
            THROW 50011, N'Không tìm thấy đơn hàng.', 1;

        -- 2. Khóa Payments SAU (UPDLOCK, ROWLOCK)
        SELECT
            @PaymentId     = PaymentId,
            @PaymentMethod = Method,
            @PaymentStatus = Status,
            @PaymentAmount = Amount
        FROM dbo.Payments WITH (UPDLOCK, ROWLOCK)
        WHERE OrderId = @OrderId;

        IF @PaymentId IS NULL
            THROW 50012, N'Không tìm thấy bản ghi thanh toán.', 1;

        IF @PaymentStatus = N'Paid'
            THROW 50013, N'Đơn hàng này đã được thanh toán trước đó (chặn thanh toán trùng).', 1;

        IF @PaymentStatus <> N'Pending'
            THROW 50014, N'Trạng thái thanh toán hiện tại không cho phép xác nhận.', 1;

        -- Kiểm tra trùng mã giao dịch thanh toán
        IF EXISTS (SELECT 1 FROM dbo.Payments WHERE TransactionReference = @TransactionReference)
            THROW 50015, N'Mã tham chiếu giao dịch này đã được sử dụng cho một đơn hàng khác.', 1;

        -- 3. Kiểm tra quy tắc trạng thái theo phương thức COD / VietQR
        IF @PaymentMethod = N'VietQR' AND @OrderStatus <> N'Pending'
            THROW 50016, N'Chỉ xác nhận VietQR khi đơn hàng đang ở trạng thái Pending.', 1;

        IF @PaymentMethod = N'COD' AND @OrderStatus NOT IN (N'Shipped', N'Delivered')
            THROW 50017, N'Chỉ xác nhận thu COD khi đơn hàng đang ở trạng thái Shipped hoặc Delivered.', 1;

        -- 4. Cập nhật Payments -> Paid
        UPDATE dbo.Payments
        SET Status               = N'Paid',
            TransactionReference = @TransactionReference,
            PaidAt               = @Now,
            UpdatedAt            = @Now
        WHERE PaymentId = @PaymentId;

        -- 5. Nếu là VietQR thì chuyển Orders sang Confirmed (Trigger tự ghi lịch sử)
        IF @PaymentMethod = N'VietQR'
        BEGIN
            UPDATE dbo.Orders
            SET Status    = N'Confirmed',
                Note      = COALESCE(@Note, N'Xác nhận thanh toán VietQR: ' + @TransactionReference),
                UpdatedAt = @Now
            WHERE OrderId = @OrderId;

            SET @OrderStatus = N'Confirmed';
        END

        COMMIT TRANSACTION;

        SELECT
            @OrderId              AS OrderId,
            @OrderNumber          AS OrderNumber,
            @OrderStatus          AS OrderStatus,
            @PaymentId            AS PaymentId,
            @PaymentMethod        AS PaymentMethod,
            N'Paid'               AS PaymentStatus,
            @TransactionReference AS TransactionReference,
            @PaymentAmount        AS PaidAmount,
            @Now                  AS PaidAt;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
