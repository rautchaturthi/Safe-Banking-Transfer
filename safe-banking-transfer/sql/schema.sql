-- Run this script in MySQL 8.0+.
CREATE DATABASE IF NOT EXISTS banking_transfer;
USE banking_transfer;

CREATE TABLE IF NOT EXISTS accounts (
    account_id BIGINT PRIMARY KEY,
    account_holder VARCHAR(100) NOT NULL,
    balance DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    CONSTRAINT chk_accounts_non_negative CHECK (balance >= 0)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS transfer_audit (
    audit_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    from_account BIGINT NOT NULL,
    to_account BIGINT NOT NULL,
    amount DECIMAL(15,2) NOT NULL,
    transfer_status VARCHAR(20) NOT NULL,
    details VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_audit_accounts (from_account, to_account),
    CONSTRAINT fk_audit_from FOREIGN KEY (from_account) REFERENCES accounts(account_id),
    CONSTRAINT fk_audit_to FOREIGN KEY (to_account) REFERENCES accounts(account_id)
) ENGINE=InnoDB;

INSERT INTO accounts (account_id, account_holder, balance) VALUES
    (1001, 'Aarav Sharma', 5000.00),
    (1002, 'Diya Patel', 2500.00)
ON DUPLICATE KEY UPDATE account_holder = VALUES(account_holder);

DROP PROCEDURE IF EXISTS transfer_funds;
DELIMITER $$

CREATE PROCEDURE transfer_funds(
    IN p_from_account BIGINT,
    IN p_to_account BIGINT,
    IN p_amount DECIMAL(15,2)
)
main: BEGIN
    DECLARE v_from_balance DECIMAL(15,2);
    DECLARE v_to_balance DECIMAL(15,2);
    DECLARE v_first_id BIGINT;
    DECLARE v_second_id BIGINT;
    DECLARE v_temp_balance DECIMAL(15,2);
    DECLARE v_missing_account BOOLEAN DEFAULT FALSE;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_missing_account = TRUE;

    -- Let the Java caller own the transaction. Propagate SQL errors so Java rolls back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        RESIGNAL;
    END;

    IF p_from_account = p_to_account THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Source and destination accounts must differ';
    END IF;

    IF p_amount IS NULL OR p_amount <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transfer amount must be greater than zero';
    END IF;

    -- Acquire row locks in a consistent order to reduce deadlock risk.
    SET v_first_id = LEAST(p_from_account, p_to_account);
    SET v_second_id = GREATEST(p_from_account, p_to_account);

    SELECT balance INTO v_from_balance
      FROM accounts WHERE account_id = v_first_id FOR UPDATE;

    SELECT balance INTO v_to_balance
      FROM accounts WHERE account_id = v_second_id FOR UPDATE;

    IF v_missing_account THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'One or both accounts do not exist';
    END IF;

    IF p_from_account <> v_first_id THEN
        SET v_temp_balance = v_from_balance;
        SET v_from_balance = v_to_balance;
        SET v_to_balance = v_temp_balance;
    END IF;

    IF v_from_balance < p_amount THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient funds';
    END IF;

    UPDATE accounts
       SET balance = balance - p_amount
     WHERE account_id = p_from_account;

    UPDATE accounts
       SET balance = balance + p_amount
     WHERE account_id = p_to_account;

    INSERT INTO transfer_audit
        (from_account, to_account, amount, transfer_status, details)
    VALUES
        (p_from_account, p_to_account, p_amount, 'SUCCESS', 'Transfer completed');

    SELECT 'SUCCESS' AS transfer_status, 'Transfer completed' AS message;
END$$

DELIMITER ;
