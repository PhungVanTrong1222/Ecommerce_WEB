/* ============================================================================
   Thủ tục đặt hàng từ giỏ hàng (dbo.usp_CreateOrder)
   - Đọc giỏ hàng đang hoạt động của khách theo thứ tự variant_id tăng dần
     (Lock Ordering -> tránh Deadlock khi 2 khách cùng đặt nhiều món).
   - Trừ tồn kho trực tiếp kèm điều kiện quantity >= @qty
     (Atomic Update -> tránh bán vượt tồn kho / Lost Update).
   - Toàn bộ các bước nằm trong 1 Transaction: lỗi ở bất kỳ bước nào đều ROLLBACK.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CreateOrder
    @user_id          BIGINT,
    @payment_method   NVARCHAR(20),
    @shipping_name    NVARCHAR(150),
    @shipping_phone   NVARCHAR(20),
    @shipping_address NVARCHAR(500),
    @shipping_fee     DECIMAL(18,2) = 0,
    @note             NVARCHAR(500) = NULL,
    @voucher_code     NVARCHAR(50)  = NULL,
    @discount_amount  DECIMAL(18,2) = 0
AS
BEGIN
    SET NOCOUNT ON;

    -- Bước 1: Kiểm tra dữ liệu đầu vào trước khi mở Transaction (giảm thời gian giữ khóa)
    IF @payment_method NOT IN (N'COD', N'VietQR')
        THROW 50001, N'Phương thức thanh toán chỉ hỗ trợ COD hoặc VietQR.', 1;

    IF @shipping_fee < 0 OR @discount_amount < 0
        THROW 50002, N'Phí vận chuyển và giảm giá không được âm.', 1;

    IF LTRIM(RTRIM(ISNULL(@shipping_name, N''))) = N''
       OR LTRIM(RTRIM(ISNULL(@shipping_phone, N''))) = N''
       OR LTRIM(RTRIM(ISNULL(@shipping_address, N''))) = N''
        THROW 50003, N'Thông tin người nhận hàng không được để trống.', 1;

    DECLARE @now           DATETIME2(6)  = SYSUTCDATETIME();
    DECLARE @cart_id       BIGINT;
    DECLARE @subtotal      DECIMAL(18,2) = 0;
    DECLARE @total         DECIMAL(18,2);
    DECLARE @order_id      BIGINT;
    DECLARE @order_num     NVARCHAR(20);
    DECLARE @payment_id    BIGINT;
    DECLARE @shipping_json NVARCHAR(MAX);
    DECLARE @vid           BIGINT;
    DECLARE @qty           INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Bước 2: Kiểm tra tài khoản đang hoạt động
        IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE id = @user_id AND status = N'Active')
            THROW 50004, N'Tài khoản không tồn tại hoặc đang bị tạm khóa.', 1;

        -- Bước 3: Tìm giỏ hàng đang hoạt động của khách hàng
        SELECT TOP 1 @cart_id = id
        FROM dbo.carts
        WHERE user_id = @user_id AND status = N'Active'
        ORDER BY id DESC;

        IF @cart_id IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.cart_items WHERE cart_id = @cart_id)
            THROW 50005, N'Giỏ hàng đang trống.', 1;

        -- Bước 4: Kiểm tra mọi sản phẩm trong giỏ vẫn đang kinh doanh (Active)
        IF EXISTS (
            SELECT 1
            FROM dbo.cart_items AS ci
            INNER JOIN dbo.product_variants AS pv ON pv.id = ci.variant_id
            INNER JOIN dbo.products         AS p  ON p.id  = pv.product_id
            INNER JOIN dbo.categories       AS c  ON c.id  = p.category_id
            WHERE ci.cart_id = @cart_id
              AND (pv.status <> N'Active' OR p.status <> N'Active' OR c.status <> N'Active')
        )
            THROW 50006, N'Có sản phẩm trong giỏ hàng đã ngừng kinh doanh.', 1;

        -- Bước 5: Trừ tồn kho từng mặt hàng theo thứ tự variant_id tăng dần (chống Deadlock)
        DECLARE cur_cart CURSOR LOCAL FAST_FORWARD FOR
            SELECT variant_id, quantity
            FROM dbo.cart_items
            WHERE cart_id = @cart_id
            ORDER BY variant_id ASC;

        OPEN cur_cart;
        FETCH NEXT FROM cur_cart INTO @vid, @qty;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            -- Trừ tồn kho nguyên tử: chỉ trừ nếu còn đủ hàng (chống Lost Update / Overselling)
            UPDATE dbo.inventory
            SET quantity = quantity - @qty, updated_at = @now
            WHERE variant_id = @vid AND quantity >= @qty;

            IF @@ROWCOUNT = 0
            BEGIN
                CLOSE cur_cart;
                DEALLOCATE cur_cart;
                THROW 50007, N'Sản phẩm không đủ số lượng tồn kho.', 1;
            END

            FETCH NEXT FROM cur_cart INTO @vid, @qty;
        END

        CLOSE cur_cart;
        DEALLOCATE cur_cart;

        -- Bước 6: Tính tổng tiền và tạo đơn hàng (Trigger tự động ghi lịch sử trạng thái)
        SELECT @subtotal = SUM(COALESCE(pv.sale_price, pv.price) * ci.quantity)
        FROM dbo.cart_items AS ci
        INNER JOIN dbo.product_variants AS pv ON pv.id = ci.variant_id
        WHERE ci.cart_id = @cart_id;

        IF @discount_amount > @subtotal
            SET @discount_amount = @subtotal;
        SET @total = @subtotal - @discount_amount + @shipping_fee;

        SET @shipping_json = N'{"fullname":"' + REPLACE(LTRIM(RTRIM(@shipping_name)), N'"', N'\"')
                           + N'","phone":"'   + REPLACE(LTRIM(RTRIM(@shipping_phone)), N'"', N'\"')
                           + N'","address":"' + REPLACE(LTRIM(RTRIM(@shipping_address)), N'"', N'\"') + N'"}';

        INSERT INTO dbo.orders (
            order_number, user_id, status, subtotal, voucher_code, discount_amount,
            shipping_fee, total_amount, shipping_address_snapshot,
            payment_method, note, created_at, updated_at
        )
        VALUES (
            N'TMP-' + LEFT(CONVERT(NVARCHAR(36), NEWID()), 15),
            @user_id, N'Pending', @subtotal, @voucher_code, @discount_amount,
            @shipping_fee, @total, @shipping_json,
            @payment_method, @note, @now, @now
        );

        SET @order_id  = SCOPE_IDENTITY();
        SET @order_num = N'ORD-' + RIGHT(N'00000000' + CAST(@order_id AS NVARCHAR(20)), 8);

        UPDATE dbo.orders SET order_number = @order_num WHERE id = @order_id;

        -- Bước 7: Lưu chi tiết đơn hàng cố định theo giá/tên lúc mua (Snapshot)
        INSERT INTO dbo.order_items (
            order_id, variant_id, product_name, variant_name, sku,
            unit_price, quantity, subtotal, created_at
        )
        SELECT
            @order_id, ci.variant_id, p.name, pv.variant_name, pv.sku,
            COALESCE(pv.sale_price, pv.price),
            ci.quantity,
            COALESCE(pv.sale_price, pv.price) * ci.quantity,
            @now
        FROM dbo.cart_items AS ci
        INNER JOIN dbo.product_variants AS pv ON pv.id = ci.variant_id
        INNER JOIN dbo.products         AS p  ON p.id  = pv.product_id
        WHERE ci.cart_id = @cart_id
        ORDER BY ci.variant_id ASC;

        -- Bước 8: Tạo bản ghi thanh toán gắn 1-1 với đơn hàng và xóa giỏ hàng
        INSERT INTO dbo.payments (order_id, method, status, amount, created_at, updated_at)
        VALUES (@order_id, @payment_method, N'Pending', @total, @now, @now);
        SET @payment_id = SCOPE_IDENTITY();

        DELETE FROM dbo.cart_items WHERE cart_id = @cart_id;

        COMMIT TRANSACTION;

        -- Trả kết quả đơn hàng vừa tạo cho tầng ứng dụng
        SELECT
            @order_id        AS OrderId,
            @order_num       AS OrderNumber,
            N'Pending'       AS OrderStatus,
            @subtotal        AS Subtotal,
            @discount_amount AS DiscountAmount,
            @shipping_fee    AS ShippingFee,
            @total           AS TotalAmount,
            @payment_id      AS PaymentId,
            @payment_method  AS PaymentMethod,
            N'Pending'       AS PaymentStatus,
            @shipping_json   AS ShippingAddressSnapshot;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
