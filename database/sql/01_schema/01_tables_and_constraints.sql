/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 01_schema/01_tables_and_constraints.sql
   Mục đích: Tạo database TechShopDB và 12 bảng lõi (PascalCase) với 5 loại
             Constraint cơ bản: PRIMARY KEY, FOREIGN KEY, UNIQUE, NOT NULL, CHECK.
   ============================================================================ */

IF DB_ID(N'TechShopDB') IS NULL
BEGIN
    CREATE DATABASE TechShopDB;
END
GO

USE TechShopDB;
GO

/* ----------------------------------------------------------------------------
   1. Xóa các bảng cũ theo thứ tự phụ thuộc (khi chạy lại script từ đầu)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.OrderStatusHistories', N'U') IS NOT NULL DROP TABLE dbo.OrderStatusHistories;
IF OBJECT_ID(N'dbo.Payments', N'U')             IS NOT NULL DROP TABLE dbo.Payments;
IF OBJECT_ID(N'dbo.OrderItems', N'U')           IS NOT NULL DROP TABLE dbo.OrderItems;
IF OBJECT_ID(N'dbo.Orders', N'U')               IS NOT NULL DROP TABLE dbo.Orders;
IF OBJECT_ID(N'dbo.CartItems', N'U')            IS NOT NULL DROP TABLE dbo.CartItems;
IF OBJECT_ID(N'dbo.Inventory', N'U')            IS NOT NULL DROP TABLE dbo.Inventory;
IF OBJECT_ID(N'dbo.ProductVariants', N'U')      IS NOT NULL DROP TABLE dbo.ProductVariants;
IF OBJECT_ID(N'dbo.Products', N'U')             IS NOT NULL DROP TABLE dbo.Products;
IF OBJECT_ID(N'dbo.Brands', N'U')               IS NOT NULL DROP TABLE dbo.Brands;
IF OBJECT_ID(N'dbo.Categories', N'U')           IS NOT NULL DROP TABLE dbo.Categories;
IF OBJECT_ID(N'dbo.Users', N'U')                IS NOT NULL DROP TABLE dbo.Users;
IF OBJECT_ID(N'dbo.Roles', N'U')                IS NOT NULL DROP TABLE dbo.Roles;
GO

/* ----------------------------------------------------------------------------
   2. Nhóm Người dùng: Roles, Users
   ---------------------------------------------------------------------------- */
CREATE TABLE dbo.Roles (
    RoleId    INT           IDENTITY(1,1) NOT NULL,
    Code      NVARCHAR(50)  NOT NULL,
    Name      NVARCHAR(100) NOT NULL,
    CreatedAt DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Roles      PRIMARY KEY (RoleId),
    CONSTRAINT UQ_Roles_Code UNIQUE (Code)
);
GO

CREATE TABLE dbo.Users (
    UserId       BIGINT        IDENTITY(1,1) NOT NULL,
    RoleId       INT           NOT NULL,
    FullName     NVARCHAR(150) NOT NULL,
    Email        NVARCHAR(320) NOT NULL,
    PasswordHash NVARCHAR(255) NOT NULL,
    Phone        NVARCHAR(20)  NULL,
    Address      NVARCHAR(500) NULL,
    Status       NVARCHAR(20)  NOT NULL DEFAULT (N'Active'),
    CreatedAt    DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt    DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Users        PRIMARY KEY (UserId),
    CONSTRAINT UQ_Users_Email  UNIQUE (Email),
    CONSTRAINT FK_Users_Roles  FOREIGN KEY (RoleId) REFERENCES dbo.Roles(RoleId) ON DELETE NO ACTION,
    CONSTRAINT CK_Users_Status CHECK (Status IN (N'Active', N'Suspended'))
);
GO

/* ----------------------------------------------------------------------------
   3. Nhóm Danh mục, Nhãn hàng, Sản phẩm, Biến thể & Tồn kho
   ---------------------------------------------------------------------------- */
CREATE TABLE dbo.Categories (
    CategoryId  INT           IDENTITY(1,1) NOT NULL,
    Name        NVARCHAR(100) NOT NULL,
    Slug        NVARCHAR(120) NOT NULL,
    Description NVARCHAR(500) NULL,
    Status      NVARCHAR(20)  NOT NULL DEFAULT (N'Active'),
    CreatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Categories        PRIMARY KEY (CategoryId),
    CONSTRAINT UQ_Categories_Slug   UNIQUE (Slug),
    CONSTRAINT CK_Categories_Status CHECK (Status IN (N'Active', N'Inactive'))
);
GO

CREATE TABLE dbo.Brands (
    BrandId     INT           IDENTITY(1,1) NOT NULL,
    Name        NVARCHAR(100) NOT NULL,
    Slug        NVARCHAR(120) NOT NULL,
    Description NVARCHAR(500) NULL,
    Status      NVARCHAR(20)  NOT NULL DEFAULT (N'Active'),
    CreatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Brands        PRIMARY KEY (BrandId),
    CONSTRAINT UQ_Brands_Name   UNIQUE (Name),
    CONSTRAINT UQ_Brands_Slug   UNIQUE (Slug),
    CONSTRAINT CK_Brands_Status CHECK (Status IN (N'Active', N'Inactive'))
);
GO

CREATE TABLE dbo.Products (
    ProductId      BIGINT         IDENTITY(1,1) NOT NULL,
    CategoryId     INT            NOT NULL,
    BrandId        INT            NOT NULL,
    Name           NVARCHAR(255)  NOT NULL,
    Slug           NVARCHAR(300)  NOT NULL,
    Description    NVARCHAR(MAX)  NULL,
    Specifications NVARCHAR(1000) NULL,
    Status         NVARCHAR(20)   NOT NULL DEFAULT (N'Active'),
    CreatedAt      DATETIME2(6)   NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt      DATETIME2(6)   NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Products            PRIMARY KEY (ProductId),
    CONSTRAINT UQ_Products_Slug       UNIQUE (Slug),
    CONSTRAINT FK_Products_Categories FOREIGN KEY (CategoryId) REFERENCES dbo.Categories(CategoryId) ON DELETE NO ACTION,
    CONSTRAINT FK_Products_Brands     FOREIGN KEY (BrandId)    REFERENCES dbo.Brands(BrandId)        ON DELETE NO ACTION,
    CONSTRAINT CK_Products_Status     CHECK (Status IN (N'Active', N'Inactive'))
);
GO

CREATE TABLE dbo.ProductVariants (
    VariantId   BIGINT        IDENTITY(1,1) NOT NULL,
    ProductId   BIGINT        NOT NULL,
    Sku         NVARCHAR(100) NOT NULL,
    VariantName NVARCHAR(255) NOT NULL,
    Price       DECIMAL(18,2) NOT NULL,
    SalePrice   DECIMAL(18,2) NULL,
    Status      NVARCHAR(20)  NOT NULL DEFAULT (N'Active'),
    CreatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_ProductVariants           PRIMARY KEY (VariantId),
    CONSTRAINT UQ_ProductVariants_Sku       UNIQUE (Sku),
    CONSTRAINT FK_ProductVariants_Products  FOREIGN KEY (ProductId) REFERENCES dbo.Products(ProductId) ON DELETE CASCADE,
    CONSTRAINT CK_ProductVariants_Price     CHECK (Price > 0),
    CONSTRAINT CK_ProductVariants_SalePrice CHECK (SalePrice IS NULL OR (SalePrice > 0 AND SalePrice <= Price)),
    CONSTRAINT CK_ProductVariants_Status    CHECK (Status IN (N'Active', N'Inactive'))
);
GO

CREATE TABLE dbo.Inventory (
    VariantId BIGINT       NOT NULL,
    Quantity  INT          NOT NULL DEFAULT (0),
    UpdatedAt DATETIME2(6) NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Inventory          PRIMARY KEY (VariantId),
    CONSTRAINT FK_Inventory_Variants FOREIGN KEY (VariantId) REFERENCES dbo.ProductVariants(VariantId) ON DELETE CASCADE,
    CONSTRAINT CK_Inventory_Quantity CHECK (Quantity >= 0)
);
GO

/* ----------------------------------------------------------------------------
   4. Nhóm Giỏ hàng, Đơn hàng, Thanh toán & Lịch sử trạng thái
   ---------------------------------------------------------------------------- */
CREATE TABLE dbo.CartItems (
    CartItemId BIGINT       IDENTITY(1,1) NOT NULL,
    UserId     BIGINT       NOT NULL,
    VariantId  BIGINT       NOT NULL,
    Quantity   INT          NOT NULL,
    CreatedAt  DATETIME2(6) NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt  DATETIME2(6) NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_CartItems          PRIMARY KEY (CartItemId),
    CONSTRAINT UQ_CartItems_UserVar  UNIQUE (UserId, VariantId),
    CONSTRAINT FK_CartItems_Users    FOREIGN KEY (UserId)    REFERENCES dbo.Users(UserId)              ON DELETE CASCADE,
    CONSTRAINT FK_CartItems_Variants FOREIGN KEY (VariantId) REFERENCES dbo.ProductVariants(VariantId) ON DELETE CASCADE,
    CONSTRAINT CK_CartItems_Quantity CHECK (Quantity > 0)
);
GO

CREATE TABLE dbo.Orders (
    OrderId         BIGINT        IDENTITY(1,1) NOT NULL,
    OrderNumber     NVARCHAR(20)  NOT NULL,
    UserId          BIGINT        NOT NULL,
    Status          NVARCHAR(30)  NOT NULL DEFAULT (N'Pending'),
    Subtotal        DECIMAL(18,2) NOT NULL,
    ShippingFee     DECIMAL(18,2) NOT NULL DEFAULT (0),
    TotalAmount     DECIMAL(18,2) NOT NULL,
    ShippingName    NVARCHAR(150) NOT NULL,
    ShippingPhone   NVARCHAR(20)  NOT NULL,
    ShippingAddress NVARCHAR(500) NOT NULL,
    PaymentMethod   NVARCHAR(20)  NOT NULL,
    Note            NVARCHAR(500) NULL,
    CreatedAt       DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt       DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Orders               PRIMARY KEY (OrderId),
    CONSTRAINT UQ_Orders_OrderNumber   UNIQUE (OrderNumber),
    CONSTRAINT FK_Orders_Users         FOREIGN KEY (UserId) REFERENCES dbo.Users(UserId) ON DELETE NO ACTION,
    CONSTRAINT CK_Orders_Status        CHECK (Status IN (N'Pending', N'Confirmed', N'Processing', N'Shipped', N'Delivered', N'Cancelled')),
    CONSTRAINT CK_Orders_Subtotal      CHECK (Subtotal >= 0),
    CONSTRAINT CK_Orders_ShippingFee   CHECK (ShippingFee >= 0),
    CONSTRAINT CK_Orders_TotalAmount   CHECK (TotalAmount >= 0 AND TotalAmount = Subtotal + ShippingFee),
    CONSTRAINT CK_Orders_PaymentMethod CHECK (PaymentMethod IN (N'COD', N'VietQR'))
);
GO

CREATE TABLE dbo.OrderItems (
    OrderItemId BIGINT        IDENTITY(1,1) NOT NULL,
    OrderId     BIGINT        NOT NULL,
    VariantId   BIGINT        NULL,
    ProductName NVARCHAR(255) NOT NULL,
    VariantName NVARCHAR(255) NOT NULL,
    Sku         NVARCHAR(100) NOT NULL,
    UnitPrice   DECIMAL(18,2) NOT NULL,
    Quantity    INT           NOT NULL,
    Subtotal    DECIMAL(18,2) NOT NULL,
    CreatedAt   DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_OrderItems          PRIMARY KEY (OrderItemId),
    CONSTRAINT FK_OrderItems_Orders   FOREIGN KEY (OrderId)   REFERENCES dbo.Orders(OrderId)            ON DELETE CASCADE,
    CONSTRAINT FK_OrderItems_Variants FOREIGN KEY (VariantId) REFERENCES dbo.ProductVariants(VariantId) ON DELETE SET NULL,
    CONSTRAINT CK_OrderItems_Price    CHECK (UnitPrice >= 0),
    CONSTRAINT CK_OrderItems_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_OrderItems_Subtotal CHECK (Subtotal = UnitPrice * Quantity)
);
GO

CREATE TABLE dbo.Payments (
    PaymentId            BIGINT        IDENTITY(1,1) NOT NULL,
    OrderId              BIGINT        NOT NULL,
    Method               NVARCHAR(20)  NOT NULL,
    Status               NVARCHAR(20)  NOT NULL DEFAULT (N'Pending'),
    Amount               DECIMAL(18,2) NOT NULL,
    TransactionReference NVARCHAR(100) NULL,
    PaidAt               DATETIME2(6)  NULL,
    CreatedAt            DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt            DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_Payments        PRIMARY KEY (PaymentId),
    CONSTRAINT UQ_Payments_Order  UNIQUE (OrderId),
    CONSTRAINT FK_Payments_Orders FOREIGN KEY (OrderId) REFERENCES dbo.Orders(OrderId) ON DELETE NO ACTION,
    CONSTRAINT CK_Payments_Method CHECK (Method IN (N'COD', N'VietQR')),
    CONSTRAINT CK_Payments_Status CHECK (Status IN (N'Pending', N'Paid', N'Failed', N'Cancelled')),
    CONSTRAINT CK_Payments_Amount CHECK (Amount >= 0)
);
GO

CREATE TABLE dbo.OrderStatusHistories (
    HistoryId  BIGINT        IDENTITY(1,1) NOT NULL,
    OrderId    BIGINT        NOT NULL,
    FromStatus NVARCHAR(30)  NULL,
    ToStatus   NVARCHAR(30)  NOT NULL,
    Note       NVARCHAR(500) NULL,
    ChangedAt  DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),

    CONSTRAINT PK_OrderStatusHistories        PRIMARY KEY (HistoryId),
    CONSTRAINT FK_OrderStatusHistories_Orders FOREIGN KEY (OrderId) REFERENCES dbo.Orders(OrderId) ON DELETE CASCADE,
    CONSTRAINT CK_OrderStatusHistories_To     CHECK (ToStatus IN (N'Pending', N'Confirmed', N'Processing', N'Shipped', N'Delivered', N'Cancelled'))
);
GO
