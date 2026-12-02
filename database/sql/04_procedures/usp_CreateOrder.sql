/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_CreateOrder.sql
   Mục đích:
     Đặt hàng từ giỏ hàng Active của khách (dbo.carts + dbo.cart_items) trong
     1 Transaction nguyên tử:
       1. Đọc dbo.cart_items và sắp xếp theo variant_id ASC (Lock Ordering chống Deadlock).
       2. Kiểm tra categories, products, product_variants đều Active.
       3. Trừ dbo.inventory bằng Atomic Conditional Update (chống Lost Update / Overselling).
       4. Tạo dbo.orders (Trigger tự ghi dbo.order_status_histories), dbo.order_items (Snapshot),
          dbo.payments (Pending) và xóa dbo.cart_items trong cùng Transaction.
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
    SET XACT_ABORT ON;

    -- Kiểm tra tham số đầu vào TRƯỚC khi mở Transaction để thu hẹp thời gian giữ Lock
    IF @payment_method NOT IN (N'COD', N'VietQR')
        THROW 50001, N'Phương thức thanh toán chỉ hỗ trợ COD hoặc VietQR.', 1;

    IF @shipping_fee < 0 OR @discount_amount < 0
        THROW 50002, N'Phí vận chuyển và số tiền giảm giá không được âm.', 1;

    IF NULLIF(LTRIM(RTRIM(@shipping_name)), N'') IS NULL
       OR NULLIF(LTRIM(RTRIM(@shipping_phone)), N'') IS NULL
       OR NULLIF(LTRIM(RTRIM(@shipping_address)), N'') IS NULL
        THROW 50003, N'Thông tin người nhận hàng (tên, SĐT, địa chỉ) không được để trống.', 1;

    DECLARE @now        DATETIME2(6)  = SYSUTCDATETIME();
    DECLARE @cart_id    BIGINT;
    DECLARE @subtotal   DECIMAL(18,2) = 0;
    DECLARE @total      DECIMAL(18,2);
    DECLARE @order_id   BIGINT;
    DECLARE @order_num  NVARCHAR(20);
    DECLARE @payment_id BIGINT;
    DECLARE @shipping_json NVARCHAR(MAX);

    -- Bảng biến lưu danh sách biến thể trong giỏ đã sắp xếp theo variant_id ASC
    DECLARE @sorted_cart TABLE (
        seq_no       INT           IDENTITY(1,1) PRIMARY KEY,
        variant_id   BIGINT        NOT NULL,
        quantity     INT           NOT NULL,
        product_name NVARCHAR(255) NULL,
        variant_name NVARCHAR(255) NULL,
        sku          NVARCHAR(100) NULL,
        unit_price   DECIMAL(18,2) NULL,
        line_sub     DECIMAL(18,2) NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Kiểm tra tài khoản người dùng đang hoạt động
        IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE id = @user_id AND status = N'Active')
            THROW 50004, N'Tài khoản người dùng không tồn tại hoặc đang bị tạm khóa.', 1;

        -- 2. Tìm giỏ hàng Active của khách và đọc danh sách biến thể sắp xếp variant_id ASC
        SELECT TOP (1) @cart_id = id
        FROM dbo.carts
        WHERE user_id = @user_id AND status = N'Active'
        ORDER BY id DESC;

        IF @cart_id IS NULL
            THROW 50005, N'Giỏ hàng đang trống, không thể tạo đơn hàng.', 1;

        INSERT INTO @sorted_cart (variant_id, quantity)
        SELECT ci.variant_id, ci.quantity
        FROM dbo.cart_items AS ci
        WHERE ci.cart_id = @cart_id
        ORDER BY ci.variant_id ASC;

        IF NOT EXISTS (SELECT 1 FROM @sorted_cart)
            THROW 50005, N'Giỏ hàng đang trống, không thể tạo đơn hàng.', 1;

        -- 3. Duyệt từng biến thể theo thứ tự variant_id ASC: kiểm tra Active & trừ kho nguyên tử
        DECLARE @idx         INT = 1;
        DECLARE @max_idx     INT = (SELECT COUNT(*) FROM @sorted_cart);
        DECLARE @cur_var_id  BIGINT;
        DECLARE @cur_qty     INT;
        DECLARE @p_name      NVARCHAR(255);
        DECLARE @v_name      NVARCHAR(255);
        DECLARE @sku         NVARCHAR(100);
        DECLARE @unit_price  DECIMAL(18,2);

        WHILE @idx <= @max_idx
        BEGIN
            SELECT @cur_var_id = variant_id, @cur_qty = quantity
            FROM @sorted_cart
            WHERE seq_no = @idx;

            SET @p_name = NULL;

            SELECT
                @p_name     = p.name,
                @v_name     = pv.variant_name,
                @sku        = pv.sku,
                @unit_price = COALESCE(pv.sale_price, pv.price)
            FROM dbo.product_variants AS pv
            INNER JOIN dbo.products   AS p ON p.id = pv.product_id
            INNER JOIN dbo.categories AS c ON c.id = p.category_id
            WHERE pv.id      = @cur_var_id
              AND pv.status  = N'Active'
              AND p.status   = N'Active'
              AND c.status   = N'Active';

            IF @p_name IS NULL
                THROW 50006, N'Một hoặc nhiều sản phẩm trong giỏ đã ngừng kinh doanh.', 1;

            -- Trừ tồn kho nguyên tử (Atomic Conditional Update: chống Lost Update / Overselling)
            UPDATE dbo.inventory
            SET quantity   = quantity - @cur_qty,
                updated_at = @now
            WHERE variant_id = @cur_var_id
              AND quantity  >= @cur_qty;

            IF @@ROWCOUNT = 0
                THROW 50007, N'Sản phẩm không đủ số lượng tồn kho để đáp ứng đơn hàng.', 1;

            UPDATE @sorted_cart
            SET product_name = @p_name,
                variant_name = @v_name,
                sku          = @sku,
                unit_price   = @unit_price,
                line_sub     = @unit_price * @cur_qty
            WHERE seq_no = @idx;

            SET @idx += 1;
        END

        -- 4. Tính tiền và ghi dbo.orders (Trigger tự động ghi dbo.order_status_histories)
        SELECT @subtotal = SUM(line_sub) FROM @sorted_cart;
        IF @discount_amount > @subtotal
            SET @discount_amount = @subtotal;
        SET @total = @subtotal - @discount_amount + @shipping_fee;

        SET @shipping_json = N'{"fullname":"' + STRING_ESCAPE(LTRIM(RTRIM(@shipping_name)), 'json')
                           + N'","phone":"'   + STRING_ESCAPE(LTRIM(RTRIM(@shipping_phone)), 'json')
                           + N'","address":"' + STRING_ESCAPE(LTRIM(RTRIM(@shipping_address)), 'json') + N'"}';

        INSERT INTO dbo.orders (
            order_number, user_id, status, subtotal, voucher_code, discount_amount,
            shipping_fee, total_amount, shipping_address_snapshot,
            payment_method, payment_expires_at, note, created_at, updated_at
        )
        VALUES (
            N'TMP-' + LEFT(CONVERT(NVARCHAR(36), NEWID()), 15),
            @user_id, N'Pending', @subtotal, @voucher_code, @discount_amount,
            @shipping_fee, @total, @shipping_json,
            @payment_method, NULL, @note, @now, @now
        );

        SET @order_id  = SCOPE_IDENTITY();
        SET @order_num = N'ORD-' + RIGHT(N'00000000' + CAST(@order_id AS NVARCHAR(20)), 8);

        UPDATE dbo.orders
        SET order_number = @order_num, updated_at = @now
        WHERE id = @order_id;

        -- 5. Ghi chi tiết đơn hàng Snapshot vào dbo.order_items
        INSERT INTO dbo.order_items (
            order_id, variant_id, product_name, variant_name, sku,
            unit_price, quantity, subtotal, created_at
        )
        SELECT
            @order_id, variant_id, product_name, variant_name, sku,
            unit_price, quantity, line_sub, @now
        FROM @sorted_cart
        ORDER BY seq_no ASC;

        -- 6. Tạo bản ghi thanh toán gắn 1-1 vào dbo.payments
        INSERT INTO dbo.payments (
            order_id, method, status, amount, paid_at, created_at, updated_at
        )
        VALUES (
            @order_id, @payment_method, N'Pending', @total, NULL, @now, @now
        );
        SET @payment_id = SCOPE_IDENTITY();

        -- 7. Xóa giỏ hàng trong cùng Transaction (nếu lỗi trước đó, giỏ hàng vẫn nguyên vẹn)
        DELETE FROM dbo.cart_items WHERE cart_id = @cart_id;

        COMMIT TRANSACTION;

        SELECT
            @order_id       AS OrderId,
            @order_num      AS OrderNumber,
            N'Pending'      AS OrderStatus,
            @subtotal       AS Subtotal,
            @discount_amount AS DiscountAmount,
            @shipping_fee   AS ShippingFee,
            @total          AS TotalAmount,
            @payment_id     AS PaymentId,
            @payment_method AS PaymentMethod,
            N'Pending'      AS PaymentStatus,
            @shipping_json  AS ShippingAddressSnapshot;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
