/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 02_seed/01_seed_data.sql
   Mục đích: Nạp dữ liệu mẫu cho 12 bảng lõi, sử dụng bảng CartItems và gọi
             trực tiếp 3 Stored Procedure để kiểm chứng tính nhất quán.
   ============================================================================ */

USE TechShopDB;
GO

SET NOCOUNT ON;
GO

-- 1. Roles
INSERT INTO dbo.Roles (Code, Name) VALUES
    (N'customer', N'Khách hàng'),
    (N'admin',    N'Quản trị viên');

-- 2. Users
INSERT INTO dbo.Users (RoleId, FullName, Email, PasswordHash, Phone, Address, Status) VALUES
    (2, N'Nguyễn Quản Trị', N'admin@techshop.vn',   N'$2y$12$TechShopDemoAdminHash00000000000000000000000000001', N'0901000001', N'Quận 1, TP. Hồ Chí Minh', N'Active'),
    (1, N'Trần Minh Anh',   N'minhanh@gmail.com',   N'$2y$12$TechShopDemoUserHash000000000000000000000000000002', N'0902000002', N'120 Điện Biên Phủ, Bình Thạnh, TP.HCM', N'Active'),
    (1, N'Lê Hoàng Nam',    N'hoangnam@gmail.com',  N'$2y$12$TechShopDemoUserHash000000000000000000000000000003', N'0903000003', N'45 Võ Văn Tần, Quận 3, TP.HCM', N'Active'),
    (1, N'Phạm Thu Hà',     N'thuha@gmail.com',     N'$2y$12$TechShopDemoUserHash000000000000000000000000000004', N'0904000004', N'88 Võ Văn Ngân, TP. Thủ Đức, TP.HCM', N'Active'),
    (1, N'Đỗ Văn Khóa',     N'suspended@gmail.com', N'$2y$12$TechShopDemoUserHash000000000000000000000000000005', N'0905000005', N'Quận 7, TP. Hồ Chí Minh', N'Suspended');

-- 3. Categories
INSERT INTO dbo.Categories (Name, Slug, Description, Status) VALUES
    (N'Điện thoại',    N'dien-thoai',    N'Điện thoại thông minh chính hãng', N'Active'),
    (N'Laptop',        N'laptop',        N'Máy tính xách tay văn phòng và gaming', N'Active'),
    (N'Máy tính bảng', N'may-tinh-bang', N'Tablet phục vụ học tập và giải trí', N'Active'),
    (N'Phụ kiện',      N'phu-kien',      N'Tai nghe, sạc nhanh và phụ kiện công nghệ', N'Active');

-- 4. Brands
INSERT INTO dbo.Brands (Name, Slug, Description, Status) VALUES
    (N'Apple',   N'apple',   N'Thiết bị hệ sinh thái Apple', N'Active'),
    (N'Samsung', N'samsung', N'Thiết bị di động Samsung', N'Active'),
    (N'ASUS',    N'asus',    N'Laptop Zenbook và ROG Gaming', N'Active'),
    (N'Dell',    N'dell',    N'Laptop XPS và Latitude', N'Active'),
    (N'Sony',    N'sony',    N'Thiết bị âm thanh và tai nghe chống ồn', N'Active');

-- 5. Products
INSERT INTO dbo.Products (CategoryId, BrandId, Name, Slug, Description, Specifications, Status) VALUES
    (1, 1, N'iPhone 16 Pro',            N'iphone-16-pro',            N'Flagship chip A18 Pro',           N'Chip A18 Pro; Màn hình 6.3 inch OLED 120Hz', N'Active'),
    (1, 2, N'Samsung Galaxy S24 Ultra', N'samsung-galaxy-s24-ultra', N'Flagship Android tích hợp S-Pen', N'Snapdragon 8 Gen 3; Màn hình 6.8 inch AMOLED', N'Active'),
    (2, 1, N'MacBook Air M3 13 inch',   N'macbook-air-m3-13',        N'Laptop mỏng nhẹ pin lâu',         N'Chip Apple M3; Trọng lượng 1.24 kg', N'Active'),
    (2, 3, N'ASUS ROG Zephyrus G14',    N'asus-rog-zephyrus-g14',    N'Laptop gaming màn hình OLED',     N'Ryzen 9; RTX 4060; OLED 120Hz', N'Active'),
    (2, 4, N'Dell XPS 13 9340',         N'dell-xps-13-9340',         N'Ultrabook cho lập trình viên',    N'Core Ultra 7; RAM 16GB; SSD 512GB', N'Active'),
    (3, 1, N'iPad Air M2 11 inch',      N'ipad-air-m2-11',           N'Máy tính bảng chip M2',           N'Chip Apple M2; Màn hình 11 inch Liquid Retina', N'Active'),
    (4, 5, N'Sony WH-1000XM5',          N'sony-wh-1000xm5',          N'Tai nghe chống ồn chủ động',      N'Pin 30 giờ; Bluetooth 5.2; ANC', N'Active'),
    (4, 1, N'AirPods Pro 2 USB-C',      N'airpods-pro-2-usbc',       N'Tai nghe true wireless chống ồn', N'Chip H2; Cổng sạc USB-C', N'Active');

-- 6. ProductVariants
INSERT INTO dbo.ProductVariants (ProductId, Sku, VariantName, Price, SalePrice, Status) VALUES
    (1, N'IP16P-256-BLK',  N'256GB - Titan Đen',        28990000, 27990000, N'Active'),
    (1, N'IP16P-512-DES',  N'512GB - Titan Sa Mạc',     34990000, NULL,     N'Active'),
    (2, N'S24U-256-GRY',   N'256GB - Xám Titan',        29990000, 26990000, N'Active'),
    (3, N'MBA-M3-16-256',  N'16GB / 256GB - Midnight',  27990000, 26490000, N'Active'),
    (3, N'MBA-M3-16-512',  N'16GB / 512GB - Starlight', 32990000, NULL,     N'Active'),
    (4, N'ROG-G14-16-1T',  N'16GB / 1TB - Trắng',       42990000, 40990000, N'Active'),
    (5, N'XPS13-16-512',   N'16GB / 512GB - Bạc',       39990000, NULL,     N'Active'),
    (6, N'IPAD-M2-128-BL', N'128GB Wi-Fi - Xanh',       16990000, 15990000, N'Active'),
    (7, N'SONY-XM5-BLK',   N'Đen nhám',                  8490000,  7690000, N'Active'),
    (8, N'APP2-USBC-WHT',  N'Trắng - USB-C',             6190000,  5790000, N'Active'),
    (1, N'IP16P-1TB-OLD',  N'1TB - Ngừng kinh doanh',   43990000, NULL,     N'Inactive');

-- 7. Inventory
INSERT INTO dbo.Inventory (VariantId, Quantity) VALUES
    (1, 20), (2, 3), (3, 15), (4, 12), (5, 8),
    (6, 5),  (7, 6), (8, 10), (9, 25), (10, 30), (11, 5);
GO

-- 8. Tạo 5 đơn hàng mẫu qua CartItems -> dbo.usp_CreateOrder / usp_ConfirmPayment / usp_CancelOrder

-- Đơn 1 (ORD-00000001): VietQR -> Paid -> Confirmed
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (2, 1, 1), (2, 10, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 2, @PaymentMethod = N'VietQR',
    @ShippingName = N'Trần Minh Anh', @ShippingPhone = N'0902000002',
    @ShippingAddress = N'120 Điện Biên Phủ, Bình Thạnh, TP.HCM',
    @ShippingFee = 0, @Note = N'Giao giờ hành chính';
EXEC dbo.usp_ConfirmPayment @OrderNumber = N'ORD-00000001', @TransactionReference = N'VQR-20261130-0001';

-- Đơn 2 (ORD-00000002): COD -> Confirmed -> Processing -> Shipped -> Delivered -> Paid
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (3, 4, 1), (3, 9, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 3, @PaymentMethod = N'COD',
    @ShippingName = N'Lê Hoàng Nam', @ShippingPhone = N'0903000003',
    @ShippingAddress = N'45 Võ Văn Tần, Quận 3, TP.HCM',
    @ShippingFee = 30000, @Note = N'Gọi trước khi giao';
UPDATE dbo.Orders SET Status = N'Confirmed',  Note = N'Admin duyệt đơn',  UpdatedAt = SYSUTCDATETIME() WHERE OrderNumber = N'ORD-00000002';
UPDATE dbo.Orders SET Status = N'Processing', Note = N'Đang đóng gói',    UpdatedAt = SYSUTCDATETIME() WHERE OrderNumber = N'ORD-00000002';
UPDATE dbo.Orders SET Status = N'Shipped',    Note = N'Đã giao ĐVVC',     UpdatedAt = SYSUTCDATETIME() WHERE OrderNumber = N'ORD-00000002';
UPDATE dbo.Orders SET Status = N'Delivered',  Note = N'Giao thành công',  UpdatedAt = SYSUTCDATETIME() WHERE OrderNumber = N'ORD-00000002';
EXEC dbo.usp_ConfirmPayment @OrderNumber = N'ORD-00000002', @TransactionReference = N'COD-20261130-0002';

-- Đơn 3 (ORD-00000003): VietQR đang Pending (dùng cho thực nghiệm EXP-05)
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (4, 3, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 4, @PaymentMethod = N'VietQR',
    @ShippingName = N'Phạm Thu Hà', @ShippingPhone = N'0904000004',
    @ShippingAddress = N'88 Võ Văn Ngân, TP. Thủ Đức, TP.HCM',
    @ShippingFee = 0, @Note = N'Chờ đối soát chuyển khoản';

-- Đơn 4 (ORD-00000004): COD đang Pending
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (2, 8, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 2, @PaymentMethod = N'COD',
    @ShippingName = N'Trần Minh Anh', @ShippingPhone = N'0902000002',
    @ShippingAddress = N'120 Điện Biên Phủ, Bình Thạnh, TP.HCM',
    @ShippingFee = 30000, @Note = NULL;

-- Đơn 5 (ORD-00000005): VietQR bị khách hủy -> Cancelled & hoàn kho
INSERT INTO dbo.CartItems (UserId, VariantId, Quantity) VALUES (3, 6, 1);
EXEC dbo.usp_CreateOrder
    @UserId = 3, @PaymentMethod = N'VietQR',
    @ShippingName = N'Lê Hoàng Nam', @ShippingPhone = N'0903000003',
    @ShippingAddress = N'45 Võ Văn Tần, Quận 3, TP.HCM',
    @ShippingFee = 0, @Note = N'Đặt nhầm màu';
EXEC dbo.usp_CancelOrder @OrderNumber = N'ORD-00000005', @ActorUserId = 3, @IsAdmin = 0, @Reason = N'Khách muốn đổi cấu hình khác';
GO
