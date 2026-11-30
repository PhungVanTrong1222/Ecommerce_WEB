/* ============================================================================
   TechShop Database - Kiểm thử Constraint, View, SP và Trigger
   File: 07_experiments/00_test_constraints_and_functional.sql
   ============================================================================ */

USE TechShopDB;
GO

-- TC-C01: Vi phạm UNIQUE Email trên Users
BEGIN TRY
    INSERT INTO dbo.Users (RoleId, FullName, Email, PasswordHash)
    VALUES (1, N'Trùng Email', N'minhanh@gmail.com', N'hash_test');
END TRY
BEGIN CATCH
    SELECT N'TC-C01 (UQ_Users_Email)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- TC-C02: Vi phạm CHECK SalePrice > Price
BEGIN TRY
    INSERT INTO dbo.ProductVariants (ProductId, Sku, VariantName, Price, SalePrice)
    VALUES (1, N'SKU-ERR-01', N'Test sai giá', 10000000, 12000000);
END TRY
BEGIN CATCH
    SELECT N'TC-C02 (CK_ProductVariants_SalePrice)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- TC-C03: Vi phạm CHECK Inventory.Quantity >= 0
BEGIN TRY
    UPDATE dbo.Inventory SET Quantity = -5 WHERE VariantId = 1;
END TRY
BEGIN CATCH
    SELECT N'TC-C03 (CK_Inventory_Quantity)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- TC-C04: Vi phạm CHECK Orders.TotalAmount = Subtotal + ShippingFee
BEGIN TRY
    INSERT INTO dbo.Orders (OrderNumber, UserId, Subtotal, ShippingFee, TotalAmount, ShippingName, ShippingPhone, ShippingAddress, PaymentMethod)
    VALUES (N'ORD-ERR-01', 2, 1000000, 30000, 999999, N'Test', N'0900000000', N'TP.HCM', N'COD');
END TRY
BEGIN CATCH
    SELECT N'TC-C04 (CK_Orders_TotalAmount)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- TC-C05: Vi phạm FOREIGN KEY (NO ACTION) khi xóa User đã có đơn hàng
BEGIN TRY
    DELETE FROM dbo.Users WHERE UserId = 2;
END TRY
BEGIN CATCH
    SELECT N'TC-C05 (FK_Orders_Users NO ACTION)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;

-- TC-C06: Vi phạm UNIQUE (OrderId) trên Payments (chặn tạo bản ghi thanh toán thứ 2 cho cùng đơn)
BEGIN TRY
    INSERT INTO dbo.Payments (OrderId, Method, Status, Amount)
    VALUES (1, N'VietQR', N'Pending', 1000000);
END TRY
BEGIN CATCH
    SELECT N'TC-C06 (UQ_Payments_Order)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;
GO

-- TC-F01: Kiểm tra 2 Views & SP báo cáo doanh thu
SELECT TOP (5) * FROM dbo.vw_OrderDetails ORDER BY OrderId;
SELECT * FROM dbo.vw_RevenueSummary ORDER BY RevenueDate DESC;
EXEC dbo.usp_GetRevenueReport @FromDate = NULL, @ToDate = NULL;

-- TC-F02: Kiểm tra Trigger đã ghi đủ vòng đời đơn ORD-00000002
SELECT h.HistoryId, o.OrderNumber, h.FromStatus, h.ToStatus, h.Note, h.ChangedAt
FROM dbo.OrderStatusHistories AS h
INNER JOIN dbo.Orders AS o ON o.OrderId = h.OrderId
WHERE o.OrderNumber = N'ORD-00000002'
ORDER BY h.ChangedAt ASC;

-- TC-F03: Kiểm tra chặn thanh toán trùng qua dbo.usp_ConfirmPayment trên ORD-00000001 (đã Paid)
BEGIN TRY
    EXEC dbo.usp_ConfirmPayment
        @OrderNumber          = N'ORD-00000001',
        @TransactionReference = N'VQR-DUPLICATE-TEST';
END TRY
BEGIN CATCH
    SELECT N'TC-F03 (Chặn thanh toán trùng)' AS TestCase, ERROR_NUMBER() AS ErrNo, ERROR_MESSAGE() AS ErrMsg;
END CATCH;
GO
