/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 02_seed/01_seed_data.sql
   Mục đích:
     Nạp dữ liệu nền & dữ liệu mẫu cho 12 bảng lõi (cùng giỏ hàng Active trong
     dbo.carts + dbo.cart_items) và tạo 5 đơn hàng mẫu qua 3 Stored Procedures.
   ============================================================================ */

USE TechShopDB;
GO

SET NOCOUNT ON;

-- 1. roles (2 vai trò)
INSERT INTO dbo.roles (code, name)
VALUES
    (N'customer', N'Khách hàng'),
    (N'admin',    N'Quản trị viên');

-- 2. users (5 tài khoản: 1 admin, 3 khách hàng Active, 1 khách hàng Suspended)
INSERT INTO dbo.users (role_id, fullname, email, password_hash, phone, address, status)
VALUES
    (2, N'Nguyễn Quản Trị', N'admin@techshop.vn',    N'$2y$12$ExampleBcryptHashAdmin0000000000000000000000000000000', N'0901000001', N'01 Võ Văn Ngân, TP. Thủ Đức, TP.HCM', N'Active'),
    (1, N'Trần Minh Anh',   N'minhanh@gmail.com',    N'$2y$12$ExampleBcryptHashUser020000000000000000000000000000', N'0902000002', N'123 Lê Lợi, Quận 1, TP.HCM',          N'Active'),
    (1, N'Lê Hoàng Nam',    N'hoangnam@gmail.com',   N'$2y$12$ExampleBcryptHashUser030000000000000000000000000000', N'0903000003', N'45 Võ Văn Tần, Quận 3, TP.HCM',       N'Active'),
    (1, N'Phạm Thu Hà',     N'thuha@gmail.com',      N'$2y$12$ExampleBcryptHashUser040000000000000000000000000000', N'0904000004', N'88 Nguyễn Huệ, Quận 1, TP.HCM',       N'Active'),
    (1, N'Đỗ Quốc Bảo',     N'quocbao@gmail.com',    N'$2y$12$ExampleBcryptHashUser050000000000000000000000000000', N'0905000005', N'19 Hai Bà Trưng, Quận 1, TP.HCM',     N'Suspended');

-- 3. categories (4 danh mục)
INSERT INTO dbo.categories (name, slug, description, status)
VALUES
    (N'Điện thoại thông minh', N'dien-thoai', N'Smartphone chính hãng',                 N'Active'),
    (N'Máy tính xách tay',     N'laptop',     N'Laptop học tập, văn phòng và gaming',   N'Active'),
    (N'Máy tính bảng',         N'tablet',     N'Tablet phục vụ công việc và giải trí',  N'Active'),
    (N'Phụ kiện công nghệ',    N'phu-kien',   N'Tai nghe, sạc nhanh, chuột và bàn phím', N'Active');

-- 4. products (8 sản phẩm có cột brand & specifications JSON hợp lệ)
INSERT INTO dbo.products (category_id, name, slug, brand, description, specifications, status)
VALUES
    (1, N'iPhone 16 Pro',            N'iphone-16-pro',            N'Apple',   N'Smartphone cao cấp khung Titan chip A18 Pro',         N'{"chip":"A18 Pro","screen":"6.3 inch OLED"}',    N'Active'),
    (1, N'Samsung Galaxy S25 Ultra', N'samsung-galaxy-s25-ultra', N'Samsung', N'Flagship Android tích hợp bút S-Pen',                 N'{"chip":"Snapdragon 8 Elite","screen":"6.9 inch"}', N'Active'),
    (1, N'Xiaomi 15 Pro',            N'xiaomi-15-pro',            N'Xiaomi',  N'Smartphone camera Leica sạc siêu nhanh',              N'{"chip":"Snapdragon 8 Elite","battery":"6100mAh"}', N'Active'),
    (2, N'MacBook Air M3 13 inch',   N'macbook-air-m3-13',        N'Apple',   N'Laptop mỏng nhẹ pin bền chip Apple M3',               N'{"chip":"Apple M3","weight":"1.24 kg"}',         N'Active'),
    (2, N'ASUS ROG Strix G16',       N'asus-rog-strix-g16',       N'ASUS',    N'Laptop gaming hiệu năng cao card RTX',                N'{"cpu":"Core i7-13650HX","gpu":"RTX 4060"}',     N'Active'),
    (3, N'iPad Air M2 11 inch',      N'ipad-air-m2-11',           N'Apple',   N'Máy tính bảng mạnh mẽ hỗ trợ Apple Pencil Pro',       N'{"chip":"Apple M2","screen":"11 inch Liquid"}',  N'Active'),
    (4, N'AirPods Pro 2 USB-C',      N'airpods-pro-2-usbc',       N'Apple',   N'Tai nghe chống ồn chủ động chuẩn USB-C',              N'{"anc":true,"port":"USB-C"}',                    N'Active'),
    (4, N'Sony WH-1000XM5',          N'sony-wh-1000xm5',          N'Sony',    N'Tai nghe chụp tai chống ồn hàng đầu của Sony',        N'{"anc":true,"battery":"30h"}',                   N'Active');

-- 5. product_variants (11 biến thể — biến thể 11 có status = Inactive để test chặn đặt mua)
INSERT INTO dbo.product_variants (product_id, sku, variant_name, price, sale_price, status)
VALUES
    (1, N'IP16P-128-TI',   N'128GB - Titan Tự nhiên', 28990000, 27990000, N'Active'),
    (1, N'IP16P-256-TI',   N'256GB - Titan Sa mạc',   31990000, 30990000, N'Active'),
    (2, N'S25U-256-BLK',   N'256GB - Titan Đen',      33990000, 31990000, N'Active'),
    (2, N'S25U-512-SLV',   N'512GB - Titan Bạc',      37490000, NULL,     N'Active'),
    (3, N'XM15P-256-WHT',  N'256GB - Trắng',          22990000, 21490000, N'Active'),
    (4, N'MBA-M3-16-256',  N'16GB / 256GB - Đêm xanh',27990000, 26490000, N'Active'),
    (4, N'MBA-M3-16-512',  N'16GB / 512GB - Bạc',     32990000, NULL,     N'Active'),
    (5, N'ROG-G16-4060',   N'i7 / 16GB / RTX 4060',   36990000, 34990000, N'Active'),
    (6, N'IPAD-M2-128-GY', N'Wi-Fi 128GB - Xám',      16990000, 15990000, N'Active'),
    (7, N'APP2-USBC-WHT',  N'Trắng - Cổng USB-C',      6190000,  5690000, N'Active'),
    (8, N'XM5-BLK-OLD',    N'Đen - Phiên bản cũ',      8490000,  7990000, N'Inactive');

-- 6. inventory (1-1 với product_variants)
INSERT INTO dbo.inventory (variant_id, quantity)
VALUES
    (1, 20), (2, 15), (3, 18), (4, 10), (5, 25),
    (6, 12), (7,  8), (8,  6), (9, 14), (10, 30), (11, 5);

-- 7. Tạo sẵn giỏ hàng Active trong dbo.carts cho 3 khách hàng (user_id 2, 3, 4)
INSERT INTO dbo.carts (user_id, guest_token_hash, status)
VALUES
    (2, NULL, N'Active'),
    (3, NULL, N'Active'),
    (4, NULL, N'Active');

-- 8. Tạo 5 đơn hàng mẫu đi qua đúng dbo.cart_items + 3 Stored Procedures
-- Đơn 1 (ORD-00000001): User 2 (cart_id = 1) đặt VietQR -> Xác nhận Paid (Confirmed)
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 1, 1), (1, 10, 1);
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'VietQR',
    @shipping_name = N'Trần Minh Anh', @shipping_phone = N'0902000002',
    @shipping_address = N'123 Lê Lợi, Quận 1, TP.HCM', @shipping_fee = 30000,
    @note = N'Giao giờ hành chính';
EXEC dbo.usp_ConfirmPayment
    @order_number = N'ORD-00000001', @transaction_reference = N'VQR-20261130-0001',
    @note = N'Đã đối soát chuyển khoản VietQR';

-- Đơn 2 (ORD-00000002): User 3 (cart_id = 2) đặt COD -> chuyển đủ vòng đời tới Delivered -> Xác nhận COD Paid
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 6, 1);
EXEC dbo.usp_CreateOrder
    @user_id = 3, @payment_method = N'COD',
    @shipping_name = N'Lê Hoàng Nam', @shipping_phone = N'0903000003',
    @shipping_address = N'45 Võ Văn Tần, Quận 3, TP.HCM', @shipping_fee = 0,
    @note = N'Kiểm tra máy khi nhận';
UPDATE dbo.orders SET status = N'Confirmed',  updated_at = SYSUTCDATETIME() WHERE order_number = N'ORD-00000002';
UPDATE dbo.orders SET status = N'Processing', updated_at = SYSUTCDATETIME() WHERE order_number = N'ORD-00000002';
UPDATE dbo.orders SET status = N'Shipped',    updated_at = SYSUTCDATETIME() WHERE order_number = N'ORD-00000002';
UPDATE dbo.orders SET status = N'Delivered',  updated_at = SYSUTCDATETIME() WHERE order_number = N'ORD-00000002';
EXEC dbo.usp_ConfirmPayment
    @order_number = N'ORD-00000002', @transaction_reference = N'COD-20261130-0002',
    @note = N'Shipper đã thu đủ tiền mặt COD';

-- Đơn 3 (ORD-00000003): User 4 (cart_id = 3) đặt VietQR đang Pending (dùng cho EXP-05)
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (3, 3, 1);
EXEC dbo.usp_CreateOrder
    @user_id = 4, @payment_method = N'VietQR',
    @shipping_name = N'Phạm Thu Hà', @shipping_phone = N'0904000004',
    @shipping_address = N'88 Nguyễn Huệ, Quận 1, TP.HCM', @shipping_fee = 0,
    @note = N'Đơn chờ thanh toán VietQR';

-- Đơn 4 (ORD-00000004): User 2 (cart_id = 1) đặt COD đang Pending
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (1, 9, 1);
EXEC dbo.usp_CreateOrder
    @user_id = 2, @payment_method = N'COD',
    @shipping_name = N'Trần Minh Anh', @shipping_phone = N'0902000002',
    @shipping_address = N'123 Lê Lợi, Quận 1, TP.HCM', @shipping_fee = 30000,
    @note = N'Đơn COD chờ xác nhận';

-- Đơn 5 (ORD-00000005): User 3 (cart_id = 2) đặt VietQR rồi tự hủy (Cancelled & hoàn kho)
INSERT INTO dbo.cart_items (cart_id, variant_id, quantity) VALUES (2, 8, 1);
EXEC dbo.usp_CreateOrder
    @user_id = 3, @payment_method = N'VietQR',
    @shipping_name = N'Lê Hoàng Nam', @shipping_phone = N'0903000003',
    @shipping_address = N'45 Võ Văn Tần, Quận 3, TP.HCM', @shipping_fee = 0,
    @note = N'Đặt nhầm cấu hình';
EXEC dbo.usp_CancelOrder
    @order_number = N'ORD-00000005', @actor_user_id = 3, @is_admin = 0,
    @reason = N'Khách đổi ý chọn mẫu khác';

PRINT N'=== Đã nạp xong dữ liệu mẫu & 5 đơn hàng mẫu cho TechShopDB ===';
GO
