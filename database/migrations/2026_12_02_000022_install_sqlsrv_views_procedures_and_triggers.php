<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Tự động cài đặt 3 Nonclustered Index, 1 Trigger, 2 Views và 4 Stored Procedures
 * từ thư mục database/sql/ lên chính cơ sở dữ liệu TechShopDB khi chạy trên SQL Server.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() !== 'sqlsrv') {
            return;
        }

        $scripts = [
            database_path('sql/01_schema/02_indexes.sql'),
            database_path('sql/05_triggers/trg_Orders_LogStatusChange.sql'),
            database_path('sql/03_views/vw_OrderDetails.sql'),
            database_path('sql/03_views/vw_RevenueSummary.sql'),
            database_path('sql/04_procedures/usp_CreateOrder.sql'),
            database_path('sql/04_procedures/usp_ConfirmPayment.sql'),
            database_path('sql/04_procedures/usp_CancelOrder.sql'),
            database_path('sql/04_procedures/usp_GetRevenueReport.sql'),
        ];

        foreach ($scripts as $path) {
            if (!is_file($path)) {
                continue;
            }

            $sql = (string) file_get_contents($path);
            // Loại bỏ lệnh USE TechShopDB để chạy đúng trên DB đang kết nối hiện tại
            $sql = preg_replace('/^\s*USE\s+\[?\w+\]?\s*;?\s*$/mi', '', $sql) ?? $sql;

            // Tách từng batch theo từ khóa GO trên dòng riêng
            $batches = preg_split('/^\s*GO\s*$/mi', $sql) ?: [];
            foreach ($batches as $batch) {
                $trimmed = trim($batch);
                if ($trimmed !== '') {
                    DB::unprepared($trimmed);
                }
            }
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() !== 'sqlsrv') {
            return;
        }

        DB::unprepared('DROP PROCEDURE IF EXISTS dbo.usp_GetRevenueReport;');
        DB::unprepared('DROP PROCEDURE IF EXISTS dbo.usp_CancelOrder;');
        DB::unprepared('DROP PROCEDURE IF EXISTS dbo.usp_ConfirmPayment;');
        DB::unprepared('DROP PROCEDURE IF EXISTS dbo.usp_CreateOrder;');
        DB::unprepared('DROP VIEW IF EXISTS dbo.vw_RevenueSummary;');
        DB::unprepared('DROP VIEW IF EXISTS dbo.vw_OrderDetails;');
        DB::unprepared('DROP TRIGGER IF EXISTS dbo.trg_Orders_LogStatusChange;');
    }
};
