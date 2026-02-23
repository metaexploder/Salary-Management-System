-- ============================================================
-- SALARY MANAGEMENT DATABASE - TRIGGERS & STORED PROCEDURES
-- ============================================================
USE salary_management;

DELIMITER $$

-- ============================================================
-- TRIGGER 1: NEW EMPLOYEE ADDED
-- Logs the event, auto-creates leave balances, attendance summary
-- ============================================================
CREATE TRIGGER trg_new_employee_added
AFTER INSERT ON employees
FOR EACH ROW
BEGIN
    -- Audit log
    INSERT INTO audit_log (event_type, table_name, record_id, emp_id, new_value, description, triggered_by)
    VALUES (
        'NEW_EMPLOYEE_ADDED',
        'employees',
        NEW.emp_id,
        NEW.emp_id,
        CONCAT('{"emp_code":"', NEW.emp_code, '","name":"', NEW.first_name, ' ', NEW.last_name,
               '","dept_id":', NEW.dept_id, ',"date_joined":"', NEW.date_joined, '"}'),
        CONCAT('New employee ', NEW.first_name, ' ', NEW.last_name, ' (', NEW.emp_code, ') added to department ', NEW.dept_id),
        'SYSTEM'
    );

    -- Auto-create leave balance for current year (Casual=12, Sick=7, Earned=15)
    INSERT IGNORE INTO leave_balance (emp_id, leave_type_id, year, entitled_days, used_days)
    SELECT NEW.emp_id, lt.leave_type_id, YEAR(CURDATE()), lt.days_per_year, 0
    FROM leave_types lt;

END$$


-- ============================================================
-- TRIGGER 2: SALARY CHANGE (UPDATE salary_structures)
-- Saves old salary to history, logs the change
-- ============================================================
CREATE TRIGGER trg_salary_changed
AFTER UPDATE ON salary_structures
FOR EACH ROW
BEGIN
    IF OLD.basic_salary != NEW.basic_salary OR OLD.hra != NEW.hra THEN
        -- Save history
        INSERT INTO salary_history (emp_id, old_basic, new_basic, old_gross, new_gross,
                                    change_reason, changed_by)
        VALUES (
            NEW.emp_id,
            OLD.basic_salary, NEW.basic_salary,
            OLD.gross_salary,  NEW.gross_salary,
            'Salary structure updated',
            'SYSTEM'
        );

        -- Audit log
        INSERT INTO audit_log (event_type, table_name, record_id, emp_id, old_value, new_value, description)
        VALUES (
            'SALARY_CHANGED',
            'salary_structures',
            NEW.structure_id,
            NEW.emp_id,
            CONCAT('{"basic":', OLD.basic_salary, ',"gross":', OLD.gross_salary, '}'),
            CONCAT('{"basic":', NEW.basic_salary, ',"gross":', NEW.gross_salary, '}'),
            CONCAT('Salary updated for emp_id ', NEW.emp_id,
                   ': Basic ', OLD.basic_salary, ' → ', NEW.basic_salary)
        );
    END IF;
END$$


-- ============================================================
-- TRIGGER 3: LEAVE REQUEST APPROVED  →  update attendance + leave_balance
-- ============================================================
CREATE TRIGGER trg_leave_approved
AFTER UPDATE ON leave_requests
FOR EACH ROW
BEGIN
    -- Only react when status changes to Approved
    IF OLD.status != 'Approved' AND NEW.status = 'Approved' THEN
        -- Deduct from leave balance
        UPDATE leave_balance
        SET used_days = used_days + NEW.total_days
        WHERE emp_id = NEW.emp_id
          AND leave_type_id = NEW.leave_type_id
          AND year = YEAR(NEW.from_date);

        -- Insert attendance rows for each leave day
        -- (Simple approach: mark the from_date in attendance as Leave)
        INSERT IGNORE INTO attendance (emp_id, att_date, status, leave_type, remarks)
        SELECT NEW.emp_id,
               DATE_ADD(NEW.from_date, INTERVAL seq DAY),
               'Leave',
               (SELECT type_name FROM leave_types WHERE leave_type_id = NEW.leave_type_id),
               CONCAT('Leave Request #', NEW.request_id)
        FROM (
            SELECT 0 AS seq UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION
            SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION
            SELECT 8 UNION SELECT 9 UNION SELECT 10 UNION SELECT 11 UNION
            SELECT 12 UNION SELECT 13 UNION SELECT 14 UNION SELECT 15 UNION
            SELECT 16 UNION SELECT 17 UNION SELECT 18 UNION SELECT 19 UNION SELECT 20
        ) nums
        WHERE DATE_ADD(NEW.from_date, INTERVAL seq DAY) <= NEW.to_date;

        -- Audit log
        INSERT INTO audit_log (event_type, table_name, record_id, emp_id, description)
        VALUES (
            'LEAVE_APPROVED',
            'leave_requests',
            NEW.request_id,
            NEW.emp_id,
            CONCAT('Leave approved for emp_id ', NEW.emp_id, ' from ', NEW.from_date, ' to ', NEW.to_date,
                   ' (', NEW.total_days, ' days). Approved by emp_id ', NEW.approved_by)
        );
    END IF;
END$$


-- ============================================================
-- TRIGGER 4: ANY PAYROLL TRANSACTION  →  log it
-- ============================================================
CREATE TRIGGER trg_payroll_transaction_insert
AFTER INSERT ON payroll
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (event_type, table_name, record_id, emp_id, new_value, description)
    VALUES (
        'PAYROLL_CREATED',
        'payroll',
        NEW.payroll_id,
        NEW.emp_id,
        CONCAT('{"pay_month":"', NEW.pay_month, '","gross":', NEW.gross_earnings,
               ',"deductions":', NEW.total_deductions, ',"net":', NEW.net_salary, '}'),
        CONCAT('Payroll record created for emp_id ', NEW.emp_id, ' for month ', NEW.pay_month)
    );
END$$

CREATE TRIGGER trg_payroll_transaction_update
AFTER UPDATE ON payroll
FOR EACH ROW
BEGIN
    IF OLD.status != NEW.status THEN
        INSERT INTO audit_log (event_type, table_name, record_id, emp_id, old_value, new_value, description)
        VALUES (
            'PAYROLL_STATUS_CHANGED',
            'payroll',
            NEW.payroll_id,
            NEW.emp_id,
            OLD.status,
            NEW.status,
            CONCAT('Payroll status changed from ', OLD.status, ' to ', NEW.status,
                   ' for emp_id ', NEW.emp_id, ' month ', NEW.pay_month)
        );
    END IF;
END$$


-- ============================================================
-- TRIGGER 5: ATTENDANCE MARKED  →  update monthly summary
-- ============================================================
CREATE TRIGGER trg_attendance_insert
AFTER INSERT ON attendance
FOR EACH ROW
BEGIN
    DECLARE v_month DATE;
    SET v_month = DATE_FORMAT(NEW.att_date, '%Y-%m-01');

    -- Upsert summary row
    INSERT INTO attendance_summary (emp_id, pay_month, working_days, days_present, days_absent, half_days, leaves_taken)
    VALUES (NEW.emp_id, v_month, 1,
            IF(NEW.status = 'Present' OR NEW.status = 'WFH', 1, 0),
            IF(NEW.status = 'Absent', 1, 0),
            IF(NEW.status = 'Half-Day', 1, 0),
            IF(NEW.status = 'Leave', 1, 0))
    ON DUPLICATE KEY UPDATE
        working_days  = working_days  + 1,
        days_present  = days_present  + IF(NEW.status IN ('Present','WFH'), 1, 0),
        days_absent   = days_absent   + IF(NEW.status = 'Absent', 1, 0),
        half_days     = half_days     + IF(NEW.status = 'Half-Day', 1, 0),
        leaves_taken  = leaves_taken  + IF(NEW.status = 'Leave', 1, 0);

    -- Audit log only for absences
    IF NEW.status = 'Absent' THEN
        INSERT INTO audit_log (event_type, table_name, record_id, emp_id, description)
        VALUES ('ATTENDANCE_ABSENT', 'attendance', NEW.attendance_id, NEW.emp_id,
                CONCAT('Employee ', NEW.emp_id, ' marked absent on ', NEW.att_date));
    END IF;
END$$


-- ============================================================
-- STORED PROCEDURE: Generate Monthly Payroll
-- ============================================================
CREATE PROCEDURE sp_generate_payroll(IN p_pay_month DATE)
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_emp_id INT;
    DECLARE v_gross DECIMAL(12,2);
    DECLARE v_pf_emp DECIMAL(10,2);
    DECLARE v_esi_emp DECIMAL(10,2);
    DECLARE v_pt DECIMAL(10,2);
    DECLARE v_days_present INT;
    DECLARE v_working_days INT;
    DECLARE v_lop DECIMAL(10,2);
    DECLARE v_bonus DECIMAL(10,2);
    DECLARE v_overtime DECIMAL(10,2);

    DECLARE cur CURSOR FOR
        SELECT e.emp_id, ss.gross_salary
        FROM employees e
        JOIN salary_structures ss ON ss.emp_id = e.emp_id
        WHERE e.status = 'Active'
          AND (ss.effective_to IS NULL OR ss.effective_to >= p_pay_month);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur;
    payroll_loop: LOOP
        FETCH cur INTO v_emp_id, v_gross;
        IF done THEN LEAVE payroll_loop; END IF;

        -- Attendance LOP calculation
        SELECT IFNULL(working_days, 26), IFNULL(days_present, 26)
        INTO v_working_days, v_days_present
        FROM attendance_summary
        WHERE emp_id = v_emp_id AND pay_month = p_pay_month;

        SET v_lop = ROUND(v_gross * (v_working_days - v_days_present) / v_working_days, 2);
        SET v_gross = v_gross - v_lop;

        -- PF = 12% of basic
        SET v_pf_emp = (SELECT ROUND(basic_salary * 0.12, 2) FROM salary_structures WHERE emp_id = v_emp_id);
        -- ESI = 0.75% of gross (if gross <= 21000)
        SET v_esi_emp = IF(v_gross <= 21000, ROUND(v_gross * 0.0075, 2), 0);
        -- Professional tax (simplified slab)
        SET v_pt = CASE
            WHEN v_gross < 10000 THEN 0
            WHEN v_gross < 15000 THEN 150
            WHEN v_gross < 25000 THEN 200
            ELSE 200
        END;

        -- Bonus from benefits
        SELECT IFNULL(SUM(amount), 0) INTO v_bonus
        FROM benefits WHERE emp_id = v_emp_id AND pay_month = p_pay_month AND benefit_type = 'Bonus';

        -- Overtime
        SELECT IFNULL(overtime_hours * 200, 0) INTO v_overtime
        FROM attendance_summary WHERE emp_id = v_emp_id AND pay_month = p_pay_month;

        -- Upsert deductions
        INSERT INTO deductions (emp_id, pay_month, pf_employee, esi_employee, professional_tax)
        VALUES (v_emp_id, p_pay_month, v_pf_emp, v_esi_emp, v_pt)
        ON DUPLICATE KEY UPDATE
            pf_employee = v_pf_emp, esi_employee = v_esi_emp, professional_tax = v_pt;

        -- Upsert payroll
        INSERT INTO payroll (emp_id, pay_month, gross_earnings, total_deductions,
                             overtime_pay, bonus, loss_of_pay, status)
        VALUES (v_emp_id, p_pay_month, v_gross,
                v_pf_emp + v_esi_emp + v_pt, v_overtime, v_bonus, v_lop, 'Draft')
        ON DUPLICATE KEY UPDATE
            gross_earnings = v_gross,
            total_deductions = v_pf_emp + v_esi_emp + v_pt,
            overtime_pay = v_overtime, bonus = v_bonus, loss_of_pay = v_lop,
            status = 'Draft';

    END LOOP;
    CLOSE cur;

    SELECT CONCAT('Payroll generated for ', p_pay_month) AS result;
END$$


-- ============================================================
-- STORED PROCEDURE: Generate Bank File
-- ============================================================
CREATE PROCEDURE sp_generate_bank_file(IN p_pay_month DATE, IN p_user VARCHAR(100))
BEGIN
    DECLARE v_total DECIMAL(15,2);
    DECLARE v_count INT;

    SELECT SUM(net_salary), COUNT(*)
    INTO v_total, v_count
    FROM payroll
    WHERE pay_month = p_pay_month AND status = 'Processed';

    INSERT INTO bank_files (pay_month, file_name, total_amount, employee_count, generated_by)
    VALUES (p_pay_month,
            CONCAT('BANK_', DATE_FORMAT(p_pay_month, '%Y%m'), '_', UNIX_TIMESTAMP(), '.txt'),
            v_total, v_count, p_user);

    -- Return bank file data
    SELECT p.emp_id, e.emp_code,
           CONCAT(e.first_name, ' ', e.last_name) AS emp_name,
           e.bank_account, e.bank_name, e.ifsc_code, p.net_salary
    FROM payroll p
    JOIN employees e ON e.emp_id = p.emp_id
    WHERE p.pay_month = p_pay_month AND p.status = 'Processed';
END$$


-- ============================================================
-- STORED PROCEDURE: Get Employee Payslip
-- ============================================================
CREATE PROCEDURE sp_get_payslip(IN p_emp_id INT, IN p_pay_month DATE)
BEGIN
    SELECT
        e.emp_code, CONCAT(e.first_name,' ',e.last_name) AS name,
        e.designation, d.dept_name,
        -- Earnings
        ss.basic_salary, ss.hra, ss.transport_allowance, ss.medical_allowance,
        ss.special_allowance, ss.lta, ss.food_allowance,
        p.overtime_pay, p.bonus, p.arrears,
        p.gross_earnings,
        -- Deductions
        ded.pf_employee, ded.esi_employee, ded.professional_tax,
        ded.tds, ded.loan_deduction, ded.other_deduction,
        p.loss_of_pay, p.total_deductions,
        -- Net
        p.net_salary,
        -- Attendance
        att.days_present, att.days_absent, att.leaves_taken,
        -- Payment
        p.payment_date, p.payment_mode, p.status AS payroll_status
    FROM payroll p
    JOIN employees e    ON e.emp_id = p.emp_id
    JOIN departments d  ON d.dept_id = e.dept_id
    LEFT JOIN salary_structures ss ON ss.emp_id = e.emp_id
    LEFT JOIN deductions ded ON ded.emp_id = p.emp_id AND ded.pay_month = p.pay_month
    LEFT JOIN attendance_summary att ON att.emp_id = p.emp_id AND att.pay_month = p.pay_month
    WHERE p.emp_id = p_emp_id AND p.pay_month = p_pay_month;
END$$


-- ============================================================
-- STORED PROCEDURE: Department Salary Report
-- ============================================================
CREATE PROCEDURE sp_dept_salary_report(IN p_pay_month DATE)
BEGIN
    SELECT
        d.dept_name,
        COUNT(p.emp_id)       AS headcount,
        SUM(p.gross_earnings) AS total_gross,
        SUM(p.total_deductions) AS total_deductions,
        SUM(p.net_salary)     AS total_net,
        AVG(p.net_salary)     AS avg_net_salary,
        MIN(p.net_salary)     AS min_salary,
        MAX(p.net_salary)     AS max_salary
    FROM payroll p
    JOIN employees e  ON e.emp_id  = p.emp_id
    JOIN departments d ON d.dept_id = e.dept_id
    WHERE p.pay_month = p_pay_month
    GROUP BY d.dept_id, d.dept_name
    ORDER BY total_net DESC;
END$$

DELIMITER ;
