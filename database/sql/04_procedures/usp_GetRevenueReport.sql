/* ============================================================================
   TechShop Database - Microsoft SQL Server (T-SQL)
   File: 04_procedures/usp_GetRevenueReport.sql
   Mục đích: Thống kê số lượng đơn hàng, sản lượng bán và doanh thu đã thanh toán
             theo khoảng thời gian, nhóm theo Danh mục và Nhãn hàng.
   ============================================================================ */

USE TechShopDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetRevenueReport
    @FromDate DATE = NULL,
    @ToDate   DATE = NULL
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
    WHERE (@FromDate IS NULL OR RevenueDate >= @FromDate)
      AND (@ToDate   IS NULL OR RevenueDate <= @ToDate)
    GROUP BY CategoryName, BrandName
    ORDER BY TotalRevenue DESC;
END;
GO
