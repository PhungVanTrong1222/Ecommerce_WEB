/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_ConfirmPayment.sql
   Mục đích:
     Xác nhận thanh toán (COD / VietQR), ngăn thanh toán trùng và đồng bộ
     trạng thái dbo.orders + dbo.payments.
   Lock Ordering: Luôn khóa dbo.orders TRƯỚC rồi mới khóa dbo.payments (UPDLOCK, ROWLOCK).
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConfirmPayment
    @order_number          NVARCHAR(20),
    @transaction_reference NVARCHAR(100),
    @note                  NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NULLIF(LTRIM(RTRIM(@transaction_reference)), N'') IS NULL
        THROW 50010, N'Mã tham chiếu giao dịch (transaction_reference) không được để trống.', 1;

    DECLARE @now            DATETIME2(6) = SYSUTCDATETIME();
    DECLARE @order_id       BIGINT;
    DECLARE @order_status   NVARCHAR(30);
    DECLARE @payment_id     BIGINT;
    DECLARE @payment_method NVARCHAR(20);
    DECLARE @payment_status NVARCHAR(20);
    DECLARE @payment_amount DECIMAL(18,2);
    DECLARE @next_attempt   INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Khóa dbo.orders TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT @order_id = id, @order_status = status
        FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
        WHERE order_number = @order_number;

        IF @order_id IS NULL
            THROW 50011, N'Không tìm thấy đơn hàng.', 1;

        -- 2. Khóa dbo.payments SAU (UPDLOCK, ROWLOCK)
        SELECT
            @payment_id     = id,
            @payment_method = method,
            @payment_status = status,
            @payment_amount = amount
        FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
        WHERE order_id = @order_id;

        IF @payment_id IS NULL
            THROW 50012, N'Không tìm thấy bản ghi thanh toán của đơn hàng.', 1;

        -- 3. Chặn thanh toán trùng lặp và kiểm tra mã giao dịch duy nhất
        IF @payment_status = N'Paid'
            THROW 50013, N'Đơn hàng này đã được xác nhận thanh toán trước đó.', 1;

        IF @payment_status <> N'Pending'
            THROW 50014, N'Trạng thái thanh toán hiện tại không cho phép xác nhận.', 1;

        IF EXISTS (
            SELECT 1 FROM dbo.payment_attempts
            WHERE transaction_reference = @transaction_reference
        )
            THROW 50015, N'Mã tham chiếu giao dịch này đã được sử dụng cho một đơn hàng khác.', 1;

        -- 4. Kiểm tra điều kiện trạng thái đơn hàng theo phương thức thanh toán (BR-10)
        IF @payment_method = N'VietQR' AND @order_status <> N'Pending'
            THROW 50016, N'Đơn VietQR chỉ được xác nhận thanh toán khi đang ở trạng thái Pending.', 1;

        IF @payment_method = N'COD' AND @order_status NOT IN (N'Shipped', N'Delivered')
            THROW 50017, N'Đơn COD chỉ được xác nhận thanh toán khi đang ở trạng thái Shipped hoặc Delivered.', 1;

        -- 5. Cập nhật dbo.payments -> Paid và lưu chứng từ đối soát vào dbo.payment_attempts
        UPDATE dbo.payments
        SET status     = N'Paid',
            paid_at    = @now,
            updated_at = @now
        WHERE id = @payment_id;

        SELECT @next_attempt = ISNULL(MAX(attempt_number), 0) + 1
        FROM dbo.payment_attempts
        WHERE payment_id = @payment_id;

        INSERT INTO dbo.payment_attempts (
            payment_id, attempt_number, transaction_reference, gateway_transaction_id,
            status, amount, gateway_response, created_at, updated_at
        )
        VALUES (
            @payment_id, @next_attempt, LTRIM(RTRIM(@transaction_reference)), NULL,
            N'Paid', @payment_amount, @note, @now, @now
        );

        -- 6. Nếu là VietQR -> chuyển dbo.orders sang Confirmed (Trigger tự ghi lịch sử)
        IF @payment_method = N'VietQR'
        BEGIN
            UPDATE dbo.orders
            SET status     = N'Confirmed',
                note       = CASE WHEN @note IS NOT NULL THEN ISNULL(note + N' | ', N'') + @note ELSE note END,
                updated_at = @now
            WHERE id = @order_id;

            SET @order_status = N'Confirmed';
        END

        COMMIT TRANSACTION;

        SELECT
            @order_id              AS OrderId,
            @order_number          AS OrderNumber,
            @order_status          AS OrderStatus,
            @payment_id            AS PaymentId,
            @payment_method        AS PaymentMethod,
            N'Paid'                AS PaymentStatus,
            @payment_amount        AS Amount,
            @transaction_reference AS TransactionReference,
            @now                   AS PaidAt;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
