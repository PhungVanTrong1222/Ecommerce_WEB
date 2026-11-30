TECHSHOP SQL SERVER - THỨ TỰ CHẠY SCRIPT TRÊN DATAGRIP / SSMS
=============================================================

1. Schema & Constraints (12 bảng lõi PascalCase):
   - 01_schema/01_tables_and_constraints.sql
   - 01_schema/02_indexes.sql

2. Trigger ghi lịch sử trạng thái đơn hàng:
   - 05_triggers/trg_Orders_LogStatusChange.sql

3. Views tra cứu & thống kê (2 Views):
   - 03_views/vw_OrderDetails.sql
   - 03_views/vw_RevenueSummary.sql

4. Stored Procedures nghiệp vụ & báo cáo (4 SPs):
   - 04_procedures/usp_CreateOrder.sql
   - 04_procedures/usp_ConfirmPayment.sql
   - 04_procedures/usp_CancelOrder.sql
   - 04_procedures/usp_GetRevenueReport.sql

5. Dữ liệu mẫu (chạy qua CartItems và 3 SP lõi):
   - 02_seed/01_seed_data.sql

6. Phân quyền & Sao lưu cơ bản:
   - 06_security_backup/01_roles_and_permissions.sql
   - 06_security_backup/02_backup_and_restore.sql

7. Kiểm thử & Thực nghiệm đa phiên (Chương 6):
   - 07_experiments/00_test_constraints_and_functional.sql
   - 07_experiments/exp01_atomicity_rollback.sql
   - 07_experiments/exp02_lost_update_oversell.sql
   - 07_experiments/exp03_isolation_levels.sql
   - 07_experiments/exp04_deadlock_and_ordering.sql
   - 07_experiments/exp05_payment_vs_cancel.sql
