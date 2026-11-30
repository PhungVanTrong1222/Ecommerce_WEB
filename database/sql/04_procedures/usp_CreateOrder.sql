/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_CreateOrder.sql
   Mục đích:
     Đọc giỏ hàng hiện tại của khách (CartItems), sắp xếp VariantId ASC
     (Lock Ordering chống Deadlock), trừ tồn kho nguyên tử (chống Lost Update),
     tạo Orders + OrderItems (Snapshot) + Payments (Pending) và xóa CartItems
     trong cùng 1 Transaction ACID.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CreateOrder
    @UserId          BIGINT,
    @PaymentMethod   NVARCHAR(20),
    @ShippingName    NVARCHAR(150),
    @ShippingPhone   NVARCHAR(20),
    @ShippingAddress NVARCHAR(500),
    @ShippingFee     DECIMAL(18,2) = 0,
    @Note            NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- 1. Kiểm tra tham số đầu vào trước khi mở Transaction
    IF @PaymentMethod NOT IN (N'COD', N'VietQR')
        THROW 50001, N'Phương thức thanh toán không hợp lệ (chỉ hỗ trợ COD hoặc VietQR).', 1;

    IF @ShippingFee < 0
        THROW 50002, N'Phí vận chuyển không được âm.', 1;

    IF NULLIF(LTRIM(RTRIM(@ShippingName)), N'') IS NULL
        OR NULLIF(LTRIM(RTRIM(@ShippingPhone)), N'') IS NULL
        OR NULLIF(LTRIM(RTRIM(@ShippingAddress)), N'') IS NULL
        THROW 50003, N'Thông tin người nhận hàng không được để trống.', 1;

    DECLARE @Now         DATETIME2(6)  = SYSUTCDATETIME();
    DECLARE @OrderId     BIGINT;
    DECLARE @OrderNumber NVARCHAR(20);
    DECLARE @Subtotal    DECIMAL(18,2) = 0;
    DECLARE @TotalAmount DECIMAL(18,2) = 0;

    -- Lưu danh sách giỏ hàng đã sắp xếp theo VariantId ASC
    DECLARE @SortedCart TABLE (
        RowNum    INT    IDENTITY(1,1) PRIMARY KEY,
        VariantId BIGINT NOT NULL,
        Quantity  INT    NOT NULL
    );

    -- Lưu snapshot giá/tên/SKU cho từng dòng đơn hàng
    DECLARE @OrderSnapshots TABLE (
        VariantId   BIGINT        NOT NULL PRIMARY KEY,
        ProductName NVARCHAR(255) NOT NULL,
        VariantName NVARCHAR(255) NOT NULL,
        Sku         NVARCHAR(100) NOT NULL,
        UnitPrice   DECIMAL(18,2) NOT NULL,
        Quantity    INT           NOT NULL,
        Subtotal    DECIMAL(18,2) NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Kiểm tra tài khoản khách hàng đang Active
        IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE UserId = @UserId AND Status = N'Active')
            THROW 50004, N'Tài khoản người dùng không tồn tại hoặc đang bị tạm khóa.', 1;

        -- 3. Đọc giỏ hàng của user và sắp xếp VariantId ASC (Lock Ordering chống Deadlock)
        INSERT INTO @SortedCart (VariantId, Quantity)
        SELECT VariantId, Quantity
        FROM dbo.CartItems
        WHERE UserId = @UserId
        ORDER BY VariantId ASC;

        IF NOT EXISTS (SELECT 1 FROM @SortedCart)
            THROW 50005, N'Giỏ hàng đang trống, không thể tạo đơn hàng.', 1;

        -- 4. Duyệt từng biến thể theo VariantId ASC: kiểm tra Active & trừ tồn kho nguyên tử
        DECLARE @MaxRow INT = (SELECT MAX(RowNum) FROM @SortedCart);
        DECLARE @CurRow INT = 1;
        DECLARE @CurVariantId BIGINT;
        DECLARE @CurQty INT;

        WHILE @CurRow <= @MaxRow
        BEGIN
            SELECT @CurVariantId = VariantId, @CurQty = Quantity
            FROM @SortedCart
            WHERE RowNum = @CurRow;

            DECLARE @ProdName  NVARCHAR(255) = NULL;
            DECLARE @VarName   NVARCHAR(255) = NULL;
            DECLARE @Sku       NVARCHAR(100) = NULL;
            DECLARE @UnitPrice DECIMAL(18,2) = NULL;

            SELECT
                @ProdName  = pr.Name,
                @VarName   = pv.VariantName,
                @Sku       = pv.Sku,
                @UnitPrice = COALESCE(pv.SalePrice, pv.Price)
            FROM dbo.ProductVariants AS pv
            INNER JOIN dbo.Products   AS pr ON pr.ProductId  = pv.ProductId
            INNER JOIN dbo.Categories AS c  ON c.CategoryId  = pr.CategoryId
            INNER JOIN dbo.Brands     AS b  ON b.BrandId     = pr.BrandId
            WHERE pv.VariantId = @CurVariantId
              AND pv.Status    = N'Active'
              AND pr.Status    = N'Active'
              AND c.Status     = N'Active'
              AND b.Status     = N'Active';

            IF @UnitPrice IS NULL
                THROW 50006, N'Một hoặc nhiều sản phẩm trong giỏ đã ngừng kinh doanh.', 1;

            -- Trừ tồn kho nguyên tử (Atomic Conditional Update chống Lost Update / Overselling)
            UPDATE dbo.Inventory
            SET Quantity  = Quantity - @CurQty,
                UpdatedAt = @Now
            WHERE VariantId = @CurVariantId
              AND Quantity >= @CurQty;

            IF @@ROWCOUNT = 0
                THROW 50007, N'Sản phẩm không đủ số lượng tồn kho để đáp ứng đơn hàng.', 1;

            INSERT INTO @OrderSnapshots (VariantId, ProductName, VariantName, Sku, UnitPrice, Quantity, Subtotal)
            VALUES (@CurVariantId, @ProdName, @VarName, @Sku, @UnitPrice, @CurQty, @UnitPrice * @CurQty);

            SET @CurRow += 1;
        END

        -- 5. Tính tổng tiền và tạo Orders (Trigger tự ghi lịch sử trạng thái ban đầu)
        SELECT @Subtotal = SUM(Subtotal) FROM @OrderSnapshots;
        SET @TotalAmount = @Subtotal + @ShippingFee;

        DECLARE @TempCode NVARCHAR(20) = N'TMP-' + CAST(@@SPID AS NVARCHAR(10));

        INSERT INTO dbo.Orders (
            OrderNumber, UserId, Status, Subtotal, ShippingFee, TotalAmount,
            ShippingName, ShippingPhone, ShippingAddress, PaymentMethod, Note,
            CreatedAt, UpdatedAt
        )
        VALUES (
            @TempCode, @UserId, N'Pending', @Subtotal, @ShippingFee, @TotalAmount,
            @ShippingName, @ShippingPhone, @ShippingAddress, @PaymentMethod, @Note,
            @Now, @Now
        );

        SET @OrderId = SCOPE_IDENTITY();
        SET @OrderNumber = N'ORD-' + RIGHT(N'00000000' + CAST(@OrderId AS NVARCHAR(20)), 8);

        UPDATE dbo.Orders
        SET OrderNumber = @OrderNumber
        WHERE OrderId = @OrderId;

        -- 6. Lưu chi tiết đơn hàng (Snapshot tên, SKU, đơn giá tại thời điểm mua)
        INSERT INTO dbo.OrderItems (
            OrderId, VariantId, ProductName, VariantName, Sku,
            UnitPrice, Quantity, Subtotal, CreatedAt
        )
        SELECT
            @OrderId, VariantId, ProductName, VariantName, Sku,
            UnitPrice, Quantity, Subtotal, @Now
        FROM @OrderSnapshots
        ORDER BY VariantId ASC;

        -- 7. Khởi tạo bản ghi thanh toán (Pending)
        INSERT INTO dbo.Payments (OrderId, Method, Status, Amount, TransactionReference, PaidAt, CreatedAt, UpdatedAt)
        VALUES (@OrderId, @PaymentMethod, N'Pending', @TotalAmount, NULL, NULL, @Now, @Now);

        -- 8. Xóa giỏ hàng sau khi đặt hàng thành công (nếu lỗi trước đó, giỏ hàng vẫn được giữ nguyên!)
        DELETE FROM dbo.CartItems WHERE UserId = @UserId;

        COMMIT TRANSACTION;

        SELECT
            o.OrderId, o.OrderNumber, o.Status AS OrderStatus,
            o.Subtotal, o.ShippingFee, o.TotalAmount, o.PaymentMethod,
            p.PaymentId, p.Status AS PaymentStatus, o.CreatedAt
        FROM dbo.Orders AS o
        INNER JOIN dbo.Payments AS p ON p.OrderId = o.OrderId
        WHERE o.OrderId = @OrderId;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
