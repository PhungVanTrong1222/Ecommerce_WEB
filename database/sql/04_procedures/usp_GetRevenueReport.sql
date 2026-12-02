/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_GetRevenueReport.sql
   Mục đích: Thống kê doanh thu đã thanh toán trong khoảng thời gian theo
             danh mục và thương hiệu từ View dbo.vw_RevenueSummary.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetRevenueReport
    @from_date DATE = NULL,
    @to_date   DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        CategoryName,
        BrandName,
        SUM(PaidOrderCount) AS TotalPaidOrders,
        SUM(UnitsSold)      AS TotalUnitsSold,
        SUM(GrossRevenue)   AS TotalRevenue
    FROM dbo.vw_RevenueSummary
    WHERE (@from_date IS NULL OR RevenueDate >= @from_date)
      AND (@to_date   IS NULL OR RevenueDate <= @to_date)
    GROUP BY CategoryName, BrandName
    ORDER BY TotalRevenue DESC;
END;
GO
