/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 01_schema/01_tables_and_constraints.sql
   Mục đích:
     Khởi tạo cơ sở dữ liệu TechShopDB trên Microsoft SQL Server với lược đồ
     bảng THẬT của hệ thống web TechShop (Laravel):
       - PHẦN A (12 bảng lõi trọng tâm báo cáo):
           1. roles                 7. carts
           2. users                 8. cart_items
           3. categories            9. orders
           4. products             10. order_items
           5. product_variants     11. payments
           6. inventory            12. order_status_histories
       - PHẦN B (8 bảng mở rộng phục vụ giao diện web đầy đủ):
           permissions, role_permissions, product_images, variant_images,
           payment_attempts, favorites, vouchers, voucher_redemptions
   ============================================================================ */

IF DB_ID(N'TechShopDB') IS NULL
BEGIN
    CREATE DATABASE TechShopDB;
END
GO

ALTER DATABASE TechShopDB SET ALLOW_SNAPSHOT_ISOLATION ON;
GO

USE TechShopDB;
GO

-- Dọn bảng cũ theo thứ tự ngược Foreign Key nếu chạy lại script
DROP TABLE IF EXISTS dbo.voucher_redemptions;
DROP TABLE IF EXISTS dbo.vouchers;
DROP TABLE IF EXISTS dbo.favorites;
DROP TABLE IF EXISTS dbo.payment_attempts;
DROP TABLE IF EXISTS dbo.variant_images;
DROP TABLE IF EXISTS dbo.product_images;
DROP TABLE IF EXISTS dbo.role_permissions;
DROP TABLE IF EXISTS dbo.permissions;
DROP TABLE IF EXISTS dbo.order_status_histories;
DROP TABLE IF EXISTS dbo.payments;
DROP TABLE IF EXISTS dbo.order_items;
DROP TABLE IF EXISTS dbo.orders;
DROP TABLE IF EXISTS dbo.cart_items;
DROP TABLE IF EXISTS dbo.carts;
DROP TABLE IF EXISTS dbo.inventory;
DROP TABLE IF EXISTS dbo.product_variants;
DROP TABLE IF EXISTS dbo.products;
DROP TABLE IF EXISTS dbo.categories;
DROP TABLE IF EXISTS dbo.users;
DROP TABLE IF EXISTS dbo.roles;
GO

/* ============================================================================
   PHẦN A: 12 BẢNG LÕI TRỌNG TÂM CỦA HỆ THỐNG TECHSHOP
   ============================================================================ */

-- 1. roles
CREATE TABLE dbo.roles (
    id         INT           IDENTITY(1,1) NOT NULL,
    code       NVARCHAR(50)  NOT NULL,
    name       NVARCHAR(100) NOT NULL,
    created_at DATETIME2(6)  NOT NULL CONSTRAINT DF_roles_created_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_roles      PRIMARY KEY (id),
    CONSTRAINT UQ_roles_code UNIQUE (code)
);
GO

-- 2. users
CREATE TABLE dbo.users (
    id            BIGINT        IDENTITY(1,1) NOT NULL,
    role_id       INT           NOT NULL,
    fullname      NVARCHAR(150) NOT NULL,
    email         NVARCHAR(320) NOT NULL,
    password_hash NVARCHAR(255) NOT NULL,
    phone         NVARCHAR(20)  NULL,
    address       NVARCHAR(MAX) NULL,
    avatar_path   NVARCHAR(500) NULL,
    status        NVARCHAR(20)  NOT NULL CONSTRAINT DF_users_status     DEFAULT (N'Active'),
    created_at    DATETIME2(6)  NOT NULL CONSTRAINT DF_users_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at    DATETIME2(6)  NOT NULL CONSTRAINT DF_users_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_users        PRIMARY KEY (id),
    CONSTRAINT UQ_users_email  UNIQUE (email),
    CONSTRAINT FK_users_roles  FOREIGN KEY (role_id) REFERENCES dbo.roles(id) ON DELETE NO ACTION,
    CONSTRAINT chk_users_status CHECK (status IN (N'Active', N'Suspended'))
);
GO

-- 3. categories
CREATE TABLE dbo.categories (
    id          INT           IDENTITY(1,1) NOT NULL,
    name        NVARCHAR(100) NOT NULL,
    slug        NVARCHAR(120) NOT NULL,
    description NVARCHAR(500) NULL,
    status      NVARCHAR(20)  NOT NULL CONSTRAINT DF_categories_status     DEFAULT (N'Active'),
    created_at  DATETIME2(6)  NOT NULL CONSTRAINT DF_categories_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at  DATETIME2(6)  NOT NULL CONSTRAINT DF_categories_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_categories        PRIMARY KEY (id),
    CONSTRAINT UQ_categories_slug   UNIQUE (slug),
    CONSTRAINT chk_categories_status CHECK (status IN (N'Active', N'Inactive'))
);
GO

-- 4. products
CREATE TABLE dbo.products (
    id             BIGINT        IDENTITY(1,1) NOT NULL,
    category_id    INT           NOT NULL,
    name           NVARCHAR(255) NOT NULL,
    slug           NVARCHAR(300) NOT NULL,
    brand          NVARCHAR(100) NULL,
    description    NVARCHAR(MAX) NULL,
    specifications NVARCHAR(MAX) NULL,
    status         NVARCHAR(20)  NOT NULL CONSTRAINT DF_products_status     DEFAULT (N'Active'),
    created_at     DATETIME2(6)  NOT NULL CONSTRAINT DF_products_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at     DATETIME2(6)  NOT NULL CONSTRAINT DF_products_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_products             PRIMARY KEY (id),
    CONSTRAINT UQ_products_slug        UNIQUE (slug),
    CONSTRAINT FK_products_categories  FOREIGN KEY (category_id) REFERENCES dbo.categories(id) ON DELETE NO ACTION,
    CONSTRAINT chk_products_status     CHECK (status IN (N'Active', N'Inactive')),
    CONSTRAINT chk_products_specifications_json CHECK (specifications IS NULL OR ISJSON(specifications) = 1)
);
GO

-- 5. product_variants
CREATE TABLE dbo.product_variants (
    id           BIGINT        IDENTITY(1,1) NOT NULL,
    product_id   BIGINT        NOT NULL,
    sku          NVARCHAR(100) NOT NULL,
    variant_name NVARCHAR(255) NOT NULL,
    price        DECIMAL(18,2) NOT NULL,
    sale_price   DECIMAL(18,2) NULL,
    status       NVARCHAR(20)  NOT NULL CONSTRAINT DF_product_variants_status     DEFAULT (N'Active'),
    created_at   DATETIME2(6)  NOT NULL CONSTRAINT DF_product_variants_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at   DATETIME2(6)  NOT NULL CONSTRAINT DF_product_variants_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_product_variants          PRIMARY KEY (id),
    CONSTRAINT UQ_product_variants_sku      UNIQUE (sku),
    CONSTRAINT FK_product_variants_products FOREIGN KEY (product_id) REFERENCES dbo.products(id) ON DELETE CASCADE,
    CONSTRAINT chk_product_variants_price      CHECK (price > 0),
    CONSTRAINT chk_product_variants_sale_price CHECK (sale_price IS NULL OR (sale_price > 0 AND sale_price <= price)),
    CONSTRAINT chk_product_variants_status     CHECK (status IN (N'Active', N'Inactive'))
);
GO

-- 6. inventory (1-1 với product_variants)
CREATE TABLE dbo.inventory (
    variant_id BIGINT       NOT NULL,
    quantity   INT          NOT NULL CONSTRAINT DF_inventory_quantity   DEFAULT (0),
    updated_at DATETIME2(6) NOT NULL CONSTRAINT DF_inventory_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_inventory          PRIMARY KEY (variant_id),
    CONSTRAINT FK_inventory_variants FOREIGN KEY (variant_id) REFERENCES dbo.product_variants(id) ON DELETE CASCADE,
    CONSTRAINT chk_inventory_quantity CHECK (quantity >= 0)
);
GO

-- 7. carts (hỗ trợ cả người dùng đăng nhập và khách vãng lai)
CREATE TABLE dbo.carts (
    id               BIGINT       IDENTITY(1,1) NOT NULL,
    user_id          BIGINT       NULL,
    guest_token_hash NCHAR(64)    NULL,
    status           NVARCHAR(20) NOT NULL CONSTRAINT DF_carts_status     DEFAULT (N'Active'),
    created_at       DATETIME2(6) NOT NULL CONSTRAINT DF_carts_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at       DATETIME2(6) NOT NULL CONSTRAINT DF_carts_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_carts        PRIMARY KEY (id),
    CONSTRAINT FK_carts_users  FOREIGN KEY (user_id) REFERENCES dbo.users(id) ON DELETE SET NULL,
    CONSTRAINT chk_carts_status CHECK (status IN (N'Active', N'Merged', N'Abandoned'))
);
GO

-- 8. cart_items
CREATE TABLE dbo.cart_items (
    id         BIGINT       IDENTITY(1,1) NOT NULL,
    cart_id    BIGINT       NOT NULL,
    variant_id BIGINT       NOT NULL,
    quantity   INT          NOT NULL,
    created_at DATETIME2(6) NOT NULL CONSTRAINT DF_cart_items_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at DATETIME2(6) NOT NULL CONSTRAINT DF_cart_items_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_cart_items            PRIMARY KEY (id),
    CONSTRAINT UQ_cart_items_cart_var   UNIQUE (cart_id, variant_id),
    CONSTRAINT FK_cart_items_carts      FOREIGN KEY (cart_id)    REFERENCES dbo.carts(id)            ON DELETE CASCADE,
    CONSTRAINT FK_cart_items_variants   FOREIGN KEY (variant_id) REFERENCES dbo.product_variants(id) ON DELETE NO ACTION,
    CONSTRAINT chk_cart_items_quantity  CHECK (quantity > 0)
);
GO

-- 9. orders
CREATE TABLE dbo.orders (
    id                        BIGINT        IDENTITY(1,1) NOT NULL,
    order_number              NVARCHAR(20)  NOT NULL,
    user_id                   BIGINT        NOT NULL,
    status                    NVARCHAR(30)  NOT NULL CONSTRAINT DF_orders_status          DEFAULT (N'Pending'),
    subtotal                  DECIMAL(18,2) NOT NULL,
    voucher_code              NVARCHAR(50)  NULL,
    discount_amount           DECIMAL(18,2) NOT NULL CONSTRAINT DF_orders_discount_amount DEFAULT (0),
    shipping_fee              DECIMAL(18,2) NOT NULL CONSTRAINT DF_orders_shipping_fee    DEFAULT (0),
    total_amount              DECIMAL(18,2) NOT NULL,
    shipping_address_snapshot NVARCHAR(MAX) NOT NULL,
    payment_method            NVARCHAR(20)  NOT NULL,
    payment_expires_at        DATETIME2(6)  NULL,
    note                      NVARCHAR(500) NULL,
    created_at                DATETIME2(6)  NOT NULL CONSTRAINT DF_orders_created_at      DEFAULT (SYSUTCDATETIME()),
    updated_at                DATETIME2(6)  NOT NULL CONSTRAINT DF_orders_updated_at      DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_orders               PRIMARY KEY (id),
    CONSTRAINT UQ_orders_order_number  UNIQUE (order_number),
    CONSTRAINT FK_orders_users         FOREIGN KEY (user_id) REFERENCES dbo.users(id) ON DELETE NO ACTION,
    CONSTRAINT chk_orders_status          CHECK (status IN (N'Pending', N'Confirmed', N'Processing', N'Shipped', N'Delivered', N'Cancelled')),
    CONSTRAINT chk_orders_subtotal        CHECK (subtotal >= 0),
    CONSTRAINT chk_orders_discount_amount CHECK (discount_amount >= 0),
    CONSTRAINT chk_orders_shipping_fee    CHECK (shipping_fee >= 0),
    CONSTRAINT chk_orders_total_amount    CHECK (total_amount >= 0 AND total_amount = subtotal - discount_amount + shipping_fee),
    CONSTRAINT chk_orders_payment_method  CHECK (payment_method IN (N'COD', N'VietQR')),
    CONSTRAINT chk_orders_shipping_address_snapshot_json CHECK (ISJSON(shipping_address_snapshot) = 1)
);
GO

-- 10. order_items
CREATE TABLE dbo.order_items (
    id           BIGINT        IDENTITY(1,1) NOT NULL,
    order_id     BIGINT        NOT NULL,
    variant_id   BIGINT        NULL,
    product_name NVARCHAR(255) NOT NULL,
    variant_name NVARCHAR(255) NOT NULL,
    sku          NVARCHAR(100) NOT NULL,
    unit_price   DECIMAL(18,2) NOT NULL,
    quantity     INT           NOT NULL,
    subtotal     DECIMAL(18,2) NOT NULL,
    created_at   DATETIME2(6)  NOT NULL CONSTRAINT DF_order_items_created_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_order_items          PRIMARY KEY (id),
    CONSTRAINT FK_order_items_orders   FOREIGN KEY (order_id)   REFERENCES dbo.orders(id)           ON DELETE CASCADE,
    CONSTRAINT FK_order_items_variants FOREIGN KEY (variant_id) REFERENCES dbo.product_variants(id) ON DELETE SET NULL,
    CONSTRAINT chk_order_items_price    CHECK (unit_price >= 0),
    CONSTRAINT chk_order_items_quantity CHECK (quantity > 0),
    CONSTRAINT chk_order_items_subtotal CHECK (subtotal = unit_price * quantity)
);
GO

-- 11. payments (1-1 với orders)
CREATE TABLE dbo.payments (
    id         BIGINT        IDENTITY(1,1) NOT NULL,
    order_id   BIGINT        NOT NULL,
    method     NVARCHAR(20)  NOT NULL,
    status     NVARCHAR(20)  NOT NULL CONSTRAINT DF_payments_status     DEFAULT (N'Pending'),
    amount     DECIMAL(18,2) NOT NULL,
    paid_at    DATETIME2(6)  NULL,
    created_at DATETIME2(6)  NOT NULL CONSTRAINT DF_payments_created_at DEFAULT (SYSUTCDATETIME()),
    updated_at DATETIME2(6)  NOT NULL CONSTRAINT DF_payments_updated_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_payments        PRIMARY KEY (id),
    CONSTRAINT UQ_payments_order  UNIQUE (order_id),
    CONSTRAINT FK_payments_orders FOREIGN KEY (order_id) REFERENCES dbo.orders(id) ON DELETE NO ACTION,
    CONSTRAINT chk_payments_method CHECK (method IN (N'COD', N'VietQR')),
    CONSTRAINT chk_payments_status CHECK (status IN (N'Pending', N'Processing', N'Paid', N'Failed', N'Cancelled')),
    CONSTRAINT chk_payments_amount CHECK (amount >= 0)
);
GO

-- 12. order_status_histories
CREATE TABLE dbo.order_status_histories (
    id            BIGINT        IDENTITY(1,1) NOT NULL,
    order_id      BIGINT        NOT NULL,
    actor_user_id BIGINT        NULL,
    from_status   NVARCHAR(30)  NULL,
    to_status     NVARCHAR(30)  NOT NULL,
    action        NVARCHAR(50)  NOT NULL,
    reason        NVARCHAR(500) NULL,
    created_at    DATETIME2(6)  NOT NULL CONSTRAINT DF_order_status_histories_created_at DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_order_status_histories        PRIMARY KEY (id),
    CONSTRAINT FK_order_status_histories_orders FOREIGN KEY (order_id)      REFERENCES dbo.orders(id) ON DELETE CASCADE,
    CONSTRAINT FK_order_status_histories_users  FOREIGN KEY (actor_user_id) REFERENCES dbo.users(id)  ON DELETE SET NULL,
    CONSTRAINT chk_order_status_histories_to    CHECK (to_status IN (N'Pending', N'Confirmed', N'Processing', N'Shipped', N'Delivered', N'Cancelled'))
);
GO

/* ============================================================================
   PHẦN B: CÁC BẢNG MỞ RỘNG PHỤC VỤ GIAO DIỆN WEB ĐẦY ĐỦ
   ============================================================================ */

CREATE TABLE dbo.permissions (
    id         INT           IDENTITY(1,1) NOT NULL,
    code       NVARCHAR(100) NOT NULL,
    name       NVARCHAR(150) NOT NULL,
    created_at DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_permissions      PRIMARY KEY (id),
    CONSTRAINT UQ_permissions_code UNIQUE (code)
);
GO

CREATE TABLE dbo.role_permissions (
    role_id       INT NOT NULL,
    permission_id INT NOT NULL,
    CONSTRAINT PK_role_permissions       PRIMARY KEY (role_id, permission_id),
    CONSTRAINT FK_role_permissions_roles FOREIGN KEY (role_id)       REFERENCES dbo.roles(id)       ON DELETE CASCADE,
    CONSTRAINT FK_role_permissions_perms FOREIGN KEY (permission_id) REFERENCES dbo.permissions(id) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.product_images (
    id         BIGINT        IDENTITY(1,1) NOT NULL,
    product_id BIGINT        NOT NULL,
    image_path NVARCHAR(500) NOT NULL,
    sort_order INT           NOT NULL DEFAULT (0),
    is_primary BIT           NOT NULL DEFAULT (0),
    created_at DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_product_images           PRIMARY KEY (id),
    CONSTRAINT UQ_product_images_prod_path UNIQUE (product_id, image_path),
    CONSTRAINT FK_product_images_products  FOREIGN KEY (product_id) REFERENCES dbo.products(id) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.variant_images (
    id         BIGINT        IDENTITY(1,1) NOT NULL,
    variant_id BIGINT        NOT NULL,
    image_path NVARCHAR(500) NOT NULL,
    sort_order INT           NOT NULL DEFAULT (0),
    is_primary BIT           NOT NULL DEFAULT (0),
    created_at DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_variant_images          PRIMARY KEY (id),
    CONSTRAINT UQ_variant_images_var_path UNIQUE (variant_id, image_path),
    CONSTRAINT FK_variant_images_variants FOREIGN KEY (variant_id) REFERENCES dbo.product_variants(id) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.payment_attempts (
    id                     BIGINT        IDENTITY(1,1) NOT NULL,
    payment_id             BIGINT        NOT NULL,
    attempt_number         INT           NOT NULL,
    transaction_reference  NVARCHAR(100) NOT NULL,
    gateway_transaction_id NVARCHAR(100) NULL,
    status                 NVARCHAR(20)  NOT NULL DEFAULT (N'Pending'),
    amount                 DECIMAL(18,2) NOT NULL,
    gateway_response       NVARCHAR(MAX) NULL,
    created_at             DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    updated_at             DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_payment_attempts           PRIMARY KEY (id),
    CONSTRAINT UQ_payment_attempts_tx_ref    UNIQUE (transaction_reference),
    CONSTRAINT FK_payment_attempts_payments  FOREIGN KEY (payment_id) REFERENCES dbo.payments(id) ON DELETE CASCADE,
    CONSTRAINT chk_payment_attempts_number   CHECK (attempt_number > 0),
    CONSTRAINT chk_payment_attempts_status   CHECK (status IN (N'Pending', N'Processing', N'Paid', N'Failed', N'Cancelled'))
);
GO

CREATE TABLE dbo.favorites (
    id         BIGINT       IDENTITY(1,1) NOT NULL,
    user_id    BIGINT       NOT NULL,
    product_id BIGINT       NOT NULL,
    created_at DATETIME2(6) NULL DEFAULT (SYSUTCDATETIME()),
    updated_at DATETIME2(6) NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_favorites          PRIMARY KEY (id),
    CONSTRAINT UQ_favorites_user_prd UNIQUE (user_id, product_id),
    CONSTRAINT FK_favorites_users    FOREIGN KEY (user_id)    REFERENCES dbo.users(id)    ON DELETE CASCADE,
    CONSTRAINT FK_favorites_products FOREIGN KEY (product_id) REFERENCES dbo.products(id) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.vouchers (
    id                  BIGINT        IDENTITY(1,1) NOT NULL,
    code                NVARCHAR(50)  NOT NULL,
    name                NVARCHAR(150) NOT NULL,
    discount_type       NVARCHAR(20)  NOT NULL,
    discount_value      DECIMAL(18,2) NOT NULL,
    max_discount_amount DECIMAL(18,2) NULL,
    min_order_amount    DECIMAL(18,2) NOT NULL DEFAULT (0),
    usage_limit         INT           NULL,
    used_count          INT           NOT NULL DEFAULT (0),
    per_user_limit      INT           NOT NULL DEFAULT (1),
    status              NVARCHAR(20)  NOT NULL DEFAULT (N'Active'),
    starts_at           DATETIME2(6)  NULL,
    ends_at             DATETIME2(6)  NULL,
    created_at          DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    updated_at          DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_vouchers             PRIMARY KEY (id),
    CONSTRAINT UQ_vouchers_code        UNIQUE (code),
    CONSTRAINT chk_vouchers_type       CHECK (discount_type IN (N'Percentage', N'FixedAmount')),
    CONSTRAINT chk_vouchers_value      CHECK (discount_value > 0),
    CONSTRAINT chk_vouchers_min_amount CHECK (min_order_amount >= 0),
    CONSTRAINT chk_vouchers_status     CHECK (status IN (N'Active', N'Inactive'))
);
GO

CREATE TABLE dbo.voucher_redemptions (
    id              BIGINT        IDENTITY(1,1) NOT NULL,
    voucher_id      BIGINT        NOT NULL,
    user_id         BIGINT        NOT NULL,
    order_id        BIGINT        NOT NULL,
    discount_amount DECIMAL(18,2) NOT NULL,
    created_at      DATETIME2(6)  NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_voucher_redemptions        PRIMARY KEY (id),
    CONSTRAINT UQ_voucher_redemptions_order  UNIQUE (order_id),
    CONSTRAINT FK_voucher_redemptions_vouch  FOREIGN KEY (voucher_id) REFERENCES dbo.vouchers(id) ON DELETE NO ACTION,
    CONSTRAINT FK_voucher_redemptions_users  FOREIGN KEY (user_id)    REFERENCES dbo.users(id)    ON DELETE NO ACTION,
    CONSTRAINT FK_voucher_redemptions_orders FOREIGN KEY (order_id)   REFERENCES dbo.orders(id)   ON DELETE NO ACTION
);
GO

PRINT N'=== Đã khởi tạo thành công cơ sở dữ liệu TechShopDB (12 bảng lõi + 8 bảng mở rộng web) ===';
GO
