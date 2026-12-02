# TechShop E-Commerce Platform — Microsoft SQL Server Edition

Hệ thống thương mại điện tử bán hàng công nghệ (**TechShop**) chạy trực tiếp trên **một cơ sở dữ liệu Microsoft SQL Server duy nhất (`TechShopDB`)**, hợp nhất hoàn toàn giữa giao diện web Laravel và bộ thiết kế cơ sở dữ liệu T-SQL (`database/sql/`) của đồ án cuối kỳ môn **Hệ quản trị Cơ sở dữ liệu**.

## 1. Một cơ sở dữ liệu thống nhất (`TechShopDB` trên SQL Server)

Cả ứng dụng web Laravel và bộ script T-SQL trong [`database/sql/`](database/sql/) đều dùng chung **chính xác 1 lược đồ bảng thật** trên SQL Server:
- **12 bảng lõi trọng tâm báo cáo:** `roles`, `users`, `categories`, `products`, `product_variants`, `inventory`, `carts`, `cart_items`, `orders`, `order_items`, `payments`, `order_status_histories`.
- **8 bảng mở rộng giao diện web:** `permissions`, `role_permissions`, `product_images`, `variant_images`, `payment_attempts`, `favorites`, `vouchers`, `voucher_redemptions`.
- **Đối tượng T-SQL cài đặt trực tiếp lên bảng thật (`database/sql/`):**
  - 4 Stored Procedures: `dbo.usp_CreateOrder`, `dbo.usp_ConfirmPayment`, `dbo.usp_CancelOrder`, `dbo.usp_GetRevenueReport`.
  - 2 Views: `dbo.vw_OrderDetails`, `dbo.vw_RevenueSummary`.
  - 1 Trigger: `dbo.trg_Orders_LogStatusChange` (`AFTER INSERT, UPDATE` trên `dbo.orders` → ghi `dbo.order_status_histories`).
  - Phân quyền 2 Database Roles (`role_customer`, `role_admin`), Full Backup/Restore và 6 tệp kiểm thử – thực nghiệm đa phiên (`07_experiments/`).

## 2. Tích hợp trực tiếp trong Laravel

- Khi chạy `php artisan migrate --seed` trên SQL Server, migration [`2026_12_02_000022_install_sqlsrv_views_procedures_and_triggers.php`](database/migrations/2026_12_02_000022_install_sqlsrv_views_procedures_and_triggers.php) sẽ **tự động cài đặt luôn** Trigger, 2 Views và 4 Stored Procedures từ `database/sql/` vào `TechShopDB`.
- Với `TECHSHOP_USE_SQLSRV_SP=true`, các nghiệp vụ đặt hàng, xác nhận thanh toán, hủy đơn và báo cáo trên web gọi trực tiếp các Stored Procedures & Views đó qua [`TechShopProcedureGateway.php`](app/Shared/Database/TechShopProcedureGateway.php) kèm cơ chế thử lại Deadlock `Error 1205/1222` tại [`SqlServerRetry.php`](app/Shared/Database/SqlServerRetry.php).

## 3. Hướng dẫn chạy nhanh

### Cách 1: Chạy trọn gói Web + SQL Server bằng Docker (không cần cài PHP/SQL Server thủ công)
1. Mở **Docker Desktop**.
2. Chạy:
   ```bash
   cp .env.example .env
   docker compose up -d --build
   docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "TechShop@2026Strong!" -C -Q "IF DB_ID(N'TechShopDB') IS NULL CREATE DATABASE TechShopDB; ALTER DATABASE TechShopDB SET ALLOW_SNAPSHOT_ISOLATION ON;"
   docker compose run --rm -e COMPOSER_PROCESS_TIMEOUT=0 app composer install --no-interaction
   docker compose up -d app
   docker compose exec app php artisan key:generate
   docker compose exec app php artisan storage:link
   docker compose exec app php artisan migrate --seed
   ```
3. Mở web tại `http://127.0.0.1:8000` và kết nối DataGrip/SSMS vào `127.0.0.1:1433` (user `sa`, pass `TechShop@2026Strong!`, database `TechShopDB`).

### Cách 2: Chạy trực tiếp bộ T-SQL trên SQL Server local bằng DataGrip / SSMS
1. Bật dịch vụ Windows **SQL Server (MSSQLSERVER)**.
2. Mở DataGrip/SSMS chạy tuần tự theo [`database/sql/00_README_run_order.txt`](database/sql/00_README_run_order.txt).
