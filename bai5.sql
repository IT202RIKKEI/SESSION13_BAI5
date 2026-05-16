USE SESSION10;

CREATE TABLE Service_Usages (
    usage_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id VARCHAR(5) NOT NULL,
    service_id INT NOT NULL,
    actual_price DECIMAL(18,2) DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id),
    FOREIGN KEY (service_id) REFERENCES Services(service_id)
);


CREATE TABLE Services (
    service_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(18,2) NOT NULL
);

-- 11. Bảng Ví điện tử (Wallets) 
CREATE TABLE Wallets (
    patient_id VARCHAR(5) PRIMARY KEY,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'Active', -- 'Active', 'Inactive'
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);


-- Chèn Dịch vụ
INSERT INTO Services (service_id, name, price) VALUES
(1, 'Sieu am o bung', 200000.00),
(2, 'Xet nghiem mau', 150000.00),
(3, 'Chup X-Quang', 250000.00);


-- Chèn Ví điện tử
INSERT INTO Wallets (patient_id, balance, status) VALUES
('BN001', 500000.00, 'Active'),    -- Test Case 1: Đủ tiền thanh toán
('BN002', 50000.00, 'Active'),     -- Test Case 3: Cháy ví (Chỉ có 50k, không đủ khám 200k)
('BN003', 1000000.00, 'Inactive'); -- Test Case 2: Nhiều tiền nhưng thẻ bị khóa


DROP PROCEDURE IF EXISTS getStatusandBalanceWallets;
DROP TRIGGER IF EXISTS AutoDeductWallet;
-- PROCEDURE LẤY RA GIÁ SẢN PHẨN
DELIMITER //
CREATE PROCEDURE getServicePrice(p_service_id INT,
								OUT p_service_price DECIMAL(18,2))
BEGIN

	SELECT price INTO p_service_price FROM services
    WHERE service_id = p_service_id;
END //

-- PROCEDURE LẤY RA số dư tk và status
DELIMITER //
CREATE PROCEDURE getStatusandBalanceWallets(p_patient_id VARCHAR(5),
								OUT p_wallet_status VARCHAR(20),
                                OUT p_wallet_balance DECIMAL(18,2))
BEGIN

	SELECT status , balance INTO p_wallet_status,p_wallet_balance  FROM wallets
    WHERE p_patient_id = patient_id;
END //



CREATE TRIGGER AutoDeductWallet 
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
	-- khai báo các biến local để lưu giá trị 
    DECLARE v_service_price DECIMAL(18,2);
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);
    
    -- lấy ra giá tiền sp
	CALL getServicePrice(NEW.service_id , v_service_price);
    -- lấy ra status và giá tiền của ví bệnh nhân
    CALL getStatusandBalanceWallets(NEW.Patient_ID, v_wallet_status, v_wallet_balance);
    
    -- bỏ giá tiền sp vào 
    SET NEW.actual_price = v_service_price;
    
    -- Ràng buộc hệ thống
    -- TRẠNG THÁI inActive WALLET
    IF v_wallet_status = 'Inactive' THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
	ELSEIF v_wallet_balance < v_service_price THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    END IF;
    
    -- CẬP NHẬT giá tiền sáu khi mua
    UPDATE wallets
    SET balance = balance - v_service_price
    WHERE Patient_ID = NEW.patient_id;
END //
DELIMITER ;

-- =====================================================
-- TEST CASE 1: GIAO DỊCH HỢP LỆ
-- BN001 có 500000 và trạng thái Active
-- Dịch vụ 1 giá 200000
-- Kết quả mong đợi:
-- INSERT thành công
-- Ví còn 300000
-- =====================================================

INSERT INTO Service_Usages(patient_id, service_id)
VALUES ('BN001', 1);

-- =====================================================
-- TEST CASE 2: THẺ KHÓA
-- BN003 có nhiều tiền nhưng status = 'Inactive'
-- Kết quả mong đợi:
-- Báo lỗi:
-- "Thất bại: Ví trả trước đang bị khóa"
-- Không thêm dữ liệu
-- Không trừ tiền
-- =====================================================

INSERT INTO Service_Usages(patient_id, service_id)
VALUES ('BN003', 1);

-- Kiểm tra ví không bị thay đổi
SELECT *
FROM Wallets
WHERE patient_id = 'BN003';



-- =====================================================
-- TEST CASE 3: CHÁY VÍ
-- BN002 chỉ có 50000
-- Dịch vụ 1 giá 200000
-- Kết quả mong đợi:
-- Báo lỗi:
-- "Thất bại: Số dư ví không đủ để thanh toán"
-- Không thêm dữ liệu
-- Không trừ tiền
-- =====================================================

INSERT INTO Service_Usages(patient_id, service_id)
VALUES ('BN002', 1);

-- Kiểm tra ví không bị thay đổi
SELECT *
FROM Wallets
WHERE patient_id = 'BN002';

