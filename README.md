# TechShop E-Commerce Platform — Microsoft SQL Server Edition

Hệ thống thương mại điện tử bán hàng công nghệ (**TechShop**) tích hợp cơ sở dữ liệu **Microsoft SQL Server (T-SQL)**, phục vụ đồ án cuối kỳ học phần **Hệ quản trị Cơ sở dữ liệu**.

## 1. Kiến trúc cơ sở dữ liệu Microsoft SQL Server (`database/sql/`)

Toàn bộ lược đồ và logic nghiệp vụ trọng tâm được triển khai tập trung theo hướng **SQL-First** trong thư mục [`database/sql/`](database/sql/) (chạy tuần tự theo [`00_README_run_order.txt`](database/sql/00_README_run_order.txt) trên DataGrip / SSMS):

- **12 bảng lõi (`PascalCase`, chuẩn 3NF):** `Roles`, `Users`, `Categories`, `Brands`, `Products`, `ProductVariants`, `Inventory`, `CartItems`, `Orders`, `OrderItems`, `Payments`, `OrderStatusHistories`.
- **Constraint & Index:** Đầy đủ 5 loại Constraint (`PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`, `DEFAULT`) và 3 Nonclustered Index trọng yếu (`IX_Products_Category_Brand`, `IX_Orders_UserId_CreatedAt`, `IX_OrderItems_OrderId`).
- **4 Stored Procedures (`database/sql/04_procedures/`):**
  - `dbo.usp_CreateOrder` — đọc `CartItems` theo `ORDER BY VariantId ASC` (Lock Ordering), trừ tồn kho nguyên tử (chống Lost Update / Overselling), tạo `Orders`/`OrderItems`/`Payments` và xóa `CartItems` trong 1 Transaction.
  - `dbo.usp_ConfirmPayment` — khóa `Orders → Payments` bằng `WITH (UPDLOCK, ROWLOCK)`, chặn thanh toán trùng và đồng bộ trạng thái COD/VietQR.
  - `dbo.usp_CancelOrder` — khóa `Orders → Payments` bằng `WITH (UPDLOCK, ROWLOCK)`, kiểm tra quyền hủy và hoàn kho theo `ORDER BY VariantId ASC`.
  - `dbo.usp_GetRevenueReport` — tổng hợp doanh thu theo danh mục và nhãn hàng từ `dbo.vw_RevenueSummary`.
- **2 Views & 1 Trigger (`database/sql/03_views/`, `database/sql/05_triggers/`):**
  - `dbo.vw_OrderDetails`, `dbo.vw_RevenueSummary`
  - `dbo.trg_Orders_LogStatusChange` (`AFTER INSERT, UPDATE` dạng set-based tự động ghi `OrderStatusHistories`).
- **Bảo mật & Sao lưu (`database/sql/06_security_backup/`):** 2 Database Roles (`role_customer`, `role_admin`) theo nguyên tắc Least Privilege và quy trình Full Backup / Restore kiểm chứng.
- **Thực nghiệm đa phiên (`database/sql/07_experiments/`):** Bộ test Constraint/nghiệp vụ cùng 5 kịch bản thực nghiệm đa phiên (Atomicity/Rollback, Lost Update + DMV Lock, 5 Isolation Levels, 4 kịch bản Deadlock + Lock Ordering, Double Payment & ConfirmPayment vs. CancelOrder).

## 2. Tích hợp tầng ứng dụng Laravel với SQL Server

- **Cấu hình mặc định `sqlsrv`:** [`config/database.php`](config/database.php), [`.env.example`](.env.example), [`Dockerfile`](Dockerfile) (`pdo_sqlsrv` + `msodbcsql18`) và [`docker-compose.yml`](docker-compose.yml) (`mcr.microsoft.com/mssql/server:2022-latest`).
- **Deadlock Retry (`Error 1205 / 1222`):** [`app/Shared/Database/SqlServerRetry.php`](app/Shared/Database/SqlServerRetry.php) bọc các giao dịch ghi trọng yếu với tối đa 3 lần thử lại.
- **Stored Procedure & View Gateway:** [`app/Shared/Database/TechShopProcedureGateway.php`](app/Shared/Database/TechShopProcedureGateway.php) gọi trực tiếp bằng Parameterized Query tới `dbo.usp_CreateOrder`, `dbo.usp_ConfirmPayment`, `dbo.usp_CancelOrder`, `dbo.usp_GetRevenueReport`, `dbo.vw_OrderDetails`, `dbo.vw_RevenueSummary` và ánh xạ mã lỗi `50001–50024` sang `BusinessException`.
- **Services & Reports:** Tích hợp vào [`CheckoutService.php`](app/Modules/Order/Services/CheckoutService.php), [`OrderService.php`](app/Modules/Order/Services/OrderService.php), [`PaymentService.php`](app/Modules/Payment/Services/PaymentService.php) và [`AdminReportController.php`](app/Modules/Order/Controllers/Admin/AdminReportController.php) (`GET /api/admin/reports/revenue`, `GET /api/admin/reports/orders/{orderNumber}`).

## 3. Hướng dẫn khởi chạy nhanh

### Cách A: Chạy bộ script T-SQL trên Microsoft SQL Server (DataGrip / SSMS)
1. Mở DataGrip hoặc SSMS kết nối tới SQL Server (`127.0.0.1:1433`).
2. Chạy lần lượt các tệp trong `database/sql/` theo đúng thứ tự ghi trong `database/sql/00_README_run_order.txt`.

### Cách B: Chạy ứng dụng Laravel kết nối SQL Server
1. Sao chép `.env.example` thành `.env` và điền `DB_HOST`, `DB_PORT=1433`, `DB_DATABASE=TechShopDB`, `DB_USERNAME`, `DB_PASSWORD`.
2. Cài PHP extensions `sqlsrv` và `pdo_sqlsrv` (hoặc chạy qua `docker compose up -d --build`).
3. Cài thư viện và khởi động:
   ```bash
   composer install
   php artisan key:generate
   php artisan serve
   ```
   - Khi kết nối tới `TechShopDB` khởi tạo từ `database/sql/`, giữ `TECHSHOP_USE_SQLSRV_SP=true` để các nghiệp vụ đặt hàng, xác nhận thanh toán, hủy đơn và báo cáo gọi trực tiếp bộ Stored Procedures & Views T-SQL.
   - Khi chạy bằng bộ Laravel Migrations tương thích SQL Server, đặt `TECHSHOP_USE_SQLSRV_SP=false` và chạy `php artisan migrate --seed`.
