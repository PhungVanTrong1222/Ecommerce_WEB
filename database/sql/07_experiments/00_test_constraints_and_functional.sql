/* ============================================================================
   TechShop Database - Kiểm thử toàn vẹn dữ liệu & Nghiệp vụ cơ bản
   File: 07_experiments/00_test_constraints_and_functional.sql
   Mục tiêu: Kiểm chứng TC-C01 -> TC-C06 (Constraints) và TC-F01 -> TC-F03 (View/SP/Trigger)
             trên đúng các bảng thật của TechShopDB.
   ============================================================================ */

USE TechShopDB;
GO

PRINT N'=== PHẦN 1: KIỂM THỬ CONSTRAINT (TC-C01 -> TC-C06) ===';

-- TC-C01: Trùng email trên dbo.users -> Kỳ vọng Error 2627 (UQ_users_email)
BEGIN TRY
    INSERT INTO dbo.users (role_id, fullname, email, password_hash)
    VALUES (1, N'Test Trùng Email', N'minhanh@gmail.com', N'hash_test');
    PRINT N'[FAIL] TC-C01: Không chặn được email trùng!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C01 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- TC-C02: sale_price > price trên dbo.product_variants -> Kỳ vọng Error 547 (chk_product_variants_sale_price)
BEGIN TRY
    INSERT INTO dbo.product_variants (product_id, sku, variant_name, price, sale_price)
    VALUES (1, N'TEST-BAD-PRICE', N'Test Giá Sai', 10000000, 12000000);
    PRINT N'[FAIL] TC-C02: Không chặn được sale_price > price!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C02 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- TC-C03: Tồn kho âm trên dbo.inventory -> Kỳ vọng Error 547 (chk_inventory_quantity)
BEGIN TRY
    UPDATE dbo.inventory SET quantity = -5 WHERE variant_id = 1;
    PRINT N'[FAIL] TC-C03: Không chặn được tồn kho âm!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C03 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- TC-C04: Sai công thức total_amount trên dbo.orders -> Kỳ vọng Error 547 (chk_orders_total_amount)
BEGIN TRY
    INSERT INTO dbo.orders (order_number, user_id, subtotal, discount_amount, shipping_fee, total_amount, shipping_address_snapshot, payment_method)
    VALUES (N'ORD-BAD-TOTAL', 2, 1000000, 0, 30000, 999999, N'{"fullname":"A","phone":"090","address":"HCM"}', N'COD');
    PRINT N'[FAIL] TC-C04: Không chặn được sai total_amount!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C04 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- TC-C05: Xóa user đã có đơn hàng -> Kỳ vọng Error 547 (FK_orders_users NO ACTION)
BEGIN TRY
    DELETE FROM dbo.users WHERE id = 2;
    PRINT N'[FAIL] TC-C05: Không chặn được xóa user đã có đơn!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C05 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;

-- TC-C06: Tạo dòng thanh toán thứ 2 cho cùng order_id -> Kỳ vọng Error 2627 (UQ_payments_order)
BEGIN TRY
    INSERT INTO dbo.payments (order_id, method, status, amount)
    VALUES (1, N'VietQR', N'Pending', 1000000);
    PRINT N'[FAIL] TC-C06: Không chặn được thanh toán trùng 1-1!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-C06 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'=== PHẦN 2: KIỂM THỬ VIEW, STORED PROCEDURE VÀ TRIGGER (TC-F01 -> TC-F03) ===';

-- TC-F01: Kiểm chứng 2 Views và SP báo cáo doanh thu
SELECT * FROM dbo.vw_OrderDetails ORDER BY OrderId, OrderItemId;
SELECT * FROM dbo.vw_RevenueSummary ORDER BY RevenueDate DESC, GrossRevenue DESC;
EXEC dbo.usp_GetRevenueReport @from_date = NULL, @to_date = NULL;

-- TC-F02: Kiểm chứng Trigger đã tự ghi đủ 5 mốc vòng đời của ORD-00000002
SELECT h.id, o.order_number, h.from_status, h.to_status, h.action, h.created_at
FROM dbo.order_status_histories AS h
INNER JOIN dbo.orders AS o ON o.id = h.order_id
WHERE o.order_number = N'ORD-00000002'
ORDER BY h.id ASC;

-- TC-F03: Kiểm chứng chặn xác nhận thanh toán lần 2 cho ORD-00000001 (đã Paid) -> Kỳ vọng lỗi 50013
BEGIN TRY
    EXEC dbo.usp_ConfirmPayment
        @order_number          = N'ORD-00000001',
        @transaction_reference = N'VQR-DUP-TEST-001';
    PRINT N'[FAIL] TC-F03: Không chặn được thanh toán trùng!';
END TRY
BEGIN CATCH
    PRINT N'[PASS] TC-F03 - Error ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE();
END CATCH;
GO
