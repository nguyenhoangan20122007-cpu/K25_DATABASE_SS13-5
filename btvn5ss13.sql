-- 1. Xóa trigger cũ nếu tồn tại
DROP TRIGGER IF EXISTS AutoDeductWallet;

DELIMITER //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    DECLARE v_service_price DECIMAL(15, 2);
    DECLARE v_wallet_balance DECIMAL(15, 2);
    DECLARE v_wallet_status VARCHAR(20);

    -- Bước 1: Tra cứu đơn giá dịch vụ
    SELECT price INTO v_service_price 
    FROM Services 
    WHERE service_id = NEW.service_id;

    -- Bước 2: Tra cứu thông tin ví của bệnh nhân
    SELECT balance, status INTO v_wallet_balance, v_wallet_status
    FROM Wallets
    WHERE patient_id = NEW.patient_id;

    -- Bước 3: Kiểm tra các ràng buộc hệ thống
    
    -- Kiểm tra trạng thái ví
    IF v_wallet_status = 'Inactive' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
    
    -- Kiểm tra số dư ví
    ELSEIF v_wallet_balance < v_service_price THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    
    -- Bước 4: Nếu hợp lệ, tiến hành thực thi
    ELSE
        -- Gán giá thực tế vào bản ghi dịch vụ đang chèn
        SET NEW.actual_price = v_service_price;
        
        -- Trừ tiền trực tiếp trong bảng Wallets
        UPDATE Wallets 
        SET balance = balance - v_service_price
        WHERE patient_id = NEW.patient_id;
    END IF;
END //

DELIMITER ;

-- KIỂM THỬ NGHIỆM THU (TEST CASES)

-- Case 1: Giao dịch hợp lệ (Sẽ thành công, ví trừ 200k còn 300k)
INSERT INTO Service_Usages (patient_id, service_id) VALUES (101, 1);
-- Kiểm tra ví sau thanh toán:
SELECT * FROM Wallets WHERE patient_id = 101;

-- Case 2: Thẻ khóa (Sẽ bị chặn & báo lỗi "Ví trả trước đang bị khóa")
INSERT INTO Service_Usages (patient_id, service_id) VALUES (102, 1);

-- Case 3: Cháy ví (Sẽ bị chặn & báo lỗi "Số dư ví không đủ để thanh toán")
INSERT INTO Service_Usages (patient_id, service_id) VALUES (103, 1);