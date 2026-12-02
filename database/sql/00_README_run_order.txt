===============================================================================
HƯỚNG DẪN THỨ TỰ CHẠY BỘ SCRIPT T-SQL TRÊN MICROSOFT SQL SERVER (TechShopDB)
(Khớp 100% lược đồ bảng thật của hệ thống web TechShop Laravel)
===============================================================================

Mở DataGrip hoặc SQL Server Management Studio (SSMS), kết nối tới SQL Server
và thực thi TUẦN TỰ các tệp dưới đây:

CÁCH A — Chạy độc lập 100% bằng T-SQL (phục vụ báo cáo & thực nghiệm):
  1. 01_schema/01_tables_and_constraints.sql
     -> Tạo TechShopDB (bật ALLOW_SNAPSHOT_ISOLATION ON) và toàn bộ bảng thật
        của web (12 bảng lõi báo cáo + các bảng mở rộng giao diện web).
  2. 01_schema/02_indexes.sql
     -> Tạo 3 Nonclustered Index trọng yếu.
  3. 05_triggers/trg_Orders_LogStatusChange.sql
     -> Cài đặt Trigger tự động ghi lịch sử trạng thái vào order_status_histories.
  4. 03_views/vw_OrderDetails.sql
  5. 03_views/vw_RevenueSummary.sql
     -> Tạo 2 View tra cứu chi tiết đơn hàng và thống kê doanh thu.
  6. 04_procedures/usp_CreateOrder.sql
  7. 04_procedures/usp_ConfirmPayment.sql
  8. 04_procedures/usp_CancelOrder.sql
  9. 04_procedures/usp_GetRevenueReport.sql
     -> Tạo 3 Stored Procedure giao dịch cốt lõi và 1 Stored Procedure báo cáo.
 10. 02_seed/01_seed_data.sql
     -> Nạp dữ liệu nền & tạo 5 đơn hàng mẫu qua carts/cart_items và 3 SP.
 11. 06_security_backup/01_roles_and_permissions.sql
     -> Thiết lập phân quyền 2 Database Role cơ bản (role_customer, role_admin).
 12. 06_security_backup/02_backup_and_restore.sql
     -> Chạy Full Backup và Restore kiểm chứng.

CÁCH B — Dựng bảng từ Web Laravel trên SQL Server rồi gắn SP/View/Trigger:
  - Bước 1: Tạo database trống TechShopDB trên SQL Server (bật ALLOW_SNAPSHOT_ISOLATION ON).
  - Bước 2: Chạy `php artisan migrate --seed` (Laravel tạo đủ bảng thật trên SQL Server).
  - Bước 3: Chạy các file từ bước 2 -> bước 9 (Index, Trigger, Views, Stored Procedures)
            trực tiếp lên TechShopDB -> Web và SQL Server dùng chung 1 database duy nhất!

BỘ KIỂM THỬ & 5 THỰC NGHIỆM ĐA PHIÊN (Chạy sau bước 10):
  - 07_experiments/00_test_constraints_and_functional.sql
  - 07_experiments/exp01_atomicity_rollback.sql
  - 07_experiments/exp02_lost_update_oversell.sql
  - 07_experiments/exp03_isolation_levels.sql
  - 07_experiments/exp04_deadlock_and_ordering.sql
  - 07_experiments/exp05_payment_vs_cancel.sql
===============================================================================
