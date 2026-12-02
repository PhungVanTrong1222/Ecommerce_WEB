/* ============================================================================
   Thủ tục xác nhận thanh toán COD / VietQR (dbo.usp_ConfirmPayment)
   - Luôn khóa bảng orders TRƯỚC rồi mới khóa bảng payments bằng (UPDLOCK, ROWLOCK)
     để chống thanh toán trùng, chống xung đột với hủy đơn và chống Deadlock.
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

    IF LTRIM(RTRIM(ISNULL(@transaction_reference, N''))) = N''
        THROW 50010, N'Mã tham chiếu giao dịch không được để trống.', 1;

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

        -- Bước 1: Khóa dòng đơn hàng TRƯỚC (UPDLOCK, ROWLOCK)
        SELECT @order_id = id, @order_status = status
        FROM dbo.orders WITH (UPDLOCK, ROWLOCK)
        WHERE order_number = @order_number;

        IF @order_id IS NULL
            THROW 50011, N'Không tìm thấy đơn hàng.', 1;

        -- Bước 2: Khóa dòng thanh toán SAU (UPDLOCK, ROWLOCK)
        SELECT
            @payment_id     = id,
            @payment_method = method,
            @payment_status = status,
            @payment_amount = amount
        FROM dbo.payments WITH (UPDLOCK, ROWLOCK)
        WHERE order_id = @order_id;

        IF @payment_id IS NULL
            THROW 50012, N'Không tìm thấy thông tin thanh toán.', 1;

        -- Bước 3: Kiểm tra chống thanh toán trùng lặp và trùng mã giao dịch
        IF @payment_status = N'Paid'
            THROW 50013, N'Đơn hàng đã được xác nhận thanh toán trước đó.', 1;

        IF @payment_status <> N'Pending'
            THROW 50014, N'Trạng thái thanh toán không hợp lệ để xác nhận.', 1;

        IF EXISTS (SELECT 1 FROM dbo.payment_attempts WHERE transaction_reference = @transaction_reference)
            THROW 50015, N'Mã tham chiếu giao dịch đã tồn tại.', 1;

        -- Bước 4: Kiểm tra trạng thái đơn hàng theo quy tắc VietQR / COD
        IF @payment_method = N'VietQR' AND @order_status <> N'Pending'
            THROW 50016, N'Đơn VietQR chỉ được xác nhận khi đang chờ xử lý (Pending).', 1;

        IF @payment_method = N'COD' AND @order_status NOT IN (N'Shipped', N'Delivered')
            THROW 50017, N'Đơn COD chỉ được xác nhận khi đang giao hoặc đã giao.', 1;

        -- Bước 5: Cập nhật thanh toán thành công và ghi chứng từ đối soát
        UPDATE dbo.payments
        SET status = N'Paid', paid_at = @now, updated_at = @now
        WHERE id = @payment_id;

        SELECT @next_attempt = ISNULL(MAX(attempt_number), 0) + 1
        FROM dbo.payment_attempts
        WHERE payment_id = @payment_id;

        INSERT INTO dbo.payment_attempts (
            payment_id, attempt_number, transaction_reference,
            status, amount, gateway_response, created_at, updated_at
        )
        VALUES (
            @payment_id, @next_attempt, LTRIM(RTRIM(@transaction_reference)),
            N'Paid', @payment_amount, @note, @now, @now
        );

        -- Bước 6: Với đơn VietQR, tự động chuyển đơn sang Confirmed (Trigger tự ghi lịch sử)
        IF @payment_method = N'VietQR'
        BEGIN
            UPDATE dbo.orders
            SET status = N'Confirmed', updated_at = @now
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
