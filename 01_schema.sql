-- ============================================================
-- SALARY MANAGEMENT DATABASE - Schema
-- ============================================================

CREATE DATABASE IF NOT EXISTS salary_management;
USE salary_management;

-- ============================================================
-- DEPARTMENTS
-- ============================================================
CREATE TABLE departments (
    dept_id        INT AUTO_INCREMENT PRIMARY KEY,
    dept_name      VARCHAR(100) NOT NULL UNIQUE,
    dept_code      VARCHAR(10)  NOT NULL UNIQUE,
    manager_id     INT,                          -- FK added after employees
    location       VARCHAR(100),
    budget         DECIMAL(15,2) DEFAULT 0.00,
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- ============================================================
-- JOB GRADES / PAY BANDS
-- ============================================================
CREATE TABLE job_grades (
    grade_id       INT AUTO_INCREMENT PRIMARY KEY,
    grade_name     VARCHAR(50)  NOT NULL UNIQUE,   -- e.g. L1, L2, Senior, Manager
    min_salary     DECIMAL(12,2) NOT NULL,
    max_salary     DECIMAL(12,2) NOT NULL,
    currency       CHAR(3)      DEFAULT 'INR'
);

-- ============================================================
-- EMPLOYEES
-- ============================================================
CREATE TABLE employees (
    emp_id         INT AUTO_INCREMENT PRIMARY KEY,
    emp_code       VARCHAR(20)  NOT NULL UNIQUE,   -- e.g. EMP001
    first_name     VARCHAR(60)  NOT NULL,
    last_name      VARCHAR(60)  NOT NULL,
    email          VARCHAR(120) NOT NULL UNIQUE,
    phone          VARCHAR(20),
    date_of_birth  DATE,
    gender         ENUM('Male','Female','Other'),
    address        TEXT,
    dept_id        INT          NOT NULL,
    grade_id       INT,
    designation    VARCHAR(100),
    employment_type ENUM('Full-Time','Part-Time','Contract','Intern') DEFAULT 'Full-Time',
    date_joined    DATE         NOT NULL,
    date_left      DATE,                           -- NULL = still employed
    status         ENUM('Active','Inactive','On-Leave','Terminated') DEFAULT 'Active',
    bank_account   VARCHAR(30),
    bank_name      VARCHAR(80),
    ifsc_code      VARCHAR(15),
    pan_number     VARCHAR(15),
    pf_number      VARCHAR(25),
    esi_number     VARCHAR(25),
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (dept_id)  REFERENCES departments(dept_id),
    FOREIGN KEY (grade_id) REFERENCES job_grades(grade_id)
);

-- Link department manager back to employees
ALTER TABLE departments
    ADD CONSTRAINT fk_dept_manager
    FOREIGN KEY (manager_id) REFERENCES employees(emp_id);

-- ============================================================
-- SALARY STRUCTURE  (CTC components)
-- ============================================================
CREATE TABLE salary_structures (
    structure_id   INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL UNIQUE,
    basic_salary   DECIMAL(12,2) NOT NULL,
    hra            DECIMAL(12,2) DEFAULT 0.00,    -- House Rent Allowance
    transport_allowance DECIMAL(12,2) DEFAULT 0.00,
    medical_allowance   DECIMAL(12,2) DEFAULT 0.00,
    special_allowance   DECIMAL(12,2) DEFAULT 0.00,
    lta            DECIMAL(12,2) DEFAULT 0.00,    -- Leave Travel Allowance
    food_allowance DECIMAL(12,2) DEFAULT 0.00,
    pf_contribution DECIMAL(12,2) DEFAULT 0.00,  -- Employer PF
    esi_contribution DECIMAL(12,2) DEFAULT 0.00, -- Employer ESI
    gross_salary   DECIMAL(12,2) GENERATED ALWAYS AS
                   (basic_salary + hra + transport_allowance + medical_allowance +
                    special_allowance + lta + food_allowance) STORED,
    effective_from DATE         NOT NULL,
    effective_to   DATE,
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME     DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id)
);

-- Salary history keeps old records when salary changes
CREATE TABLE salary_history (
    history_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    old_basic      DECIMAL(12,2),
    new_basic      DECIMAL(12,2),
    old_gross      DECIMAL(12,2),
    new_gross      DECIMAL(12,2),
    change_reason  VARCHAR(255),
    changed_by     VARCHAR(100),
    changed_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id)
);

-- ============================================================
-- TAX SLABS  (Indian IT slabs – customisable)
-- ============================================================
CREATE TABLE tax_slabs (
    slab_id        INT AUTO_INCREMENT PRIMARY KEY,
    financial_year CHAR(7)      NOT NULL,          -- e.g. 2024-25
    income_from    DECIMAL(12,2) NOT NULL,
    income_to      DECIMAL(12,2),                  -- NULL = no upper limit
    tax_rate       DECIMAL(5,2) NOT NULL,           -- percentage
    regime         ENUM('Old','New') DEFAULT 'New'
);

-- ============================================================
-- DEDUCTIONS  (monthly per-employee deductions)
-- ============================================================
CREATE TABLE deductions (
    deduction_id   INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    pay_month      DATE         NOT NULL,           -- First day of pay month
    pf_employee    DECIMAL(10,2) DEFAULT 0.00,     -- 12% of basic
    esi_employee   DECIMAL(10,2) DEFAULT 0.00,     -- 0.75% of gross
    professional_tax DECIMAL(10,2) DEFAULT 0.00,
    tds            DECIMAL(10,2) DEFAULT 0.00,
    loan_deduction DECIMAL(10,2) DEFAULT 0.00,
    other_deduction DECIMAL(10,2) DEFAULT 0.00,
    deduction_reason VARCHAR(255),
    total_deduction DECIMAL(10,2) GENERATED ALWAYS AS
                   (pf_employee + esi_employee + professional_tax +
                    tds + loan_deduction + other_deduction) STORED,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id),
    UNIQUE KEY uq_emp_month (emp_id, pay_month)
);

-- ============================================================
-- ATTENDANCE
-- ============================================================
CREATE TABLE attendance (
    attendance_id  INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    att_date       DATE         NOT NULL,
    check_in       TIME,
    check_out      TIME,
    status         ENUM('Present','Absent','Half-Day','Leave','Holiday','WFH') DEFAULT 'Present',
    leave_type     VARCHAR(50),                    -- if status = Leave
    remarks        VARCHAR(255),
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id),
    UNIQUE KEY uq_emp_date (emp_id, att_date)
);

-- Monthly attendance summary (updated by trigger)
CREATE TABLE attendance_summary (
    summary_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    pay_month      DATE         NOT NULL,
    working_days   INT          DEFAULT 0,
    days_present   INT          DEFAULT 0,
    days_absent    INT          DEFAULT 0,
    half_days      INT          DEFAULT 0,
    leaves_taken   INT          DEFAULT 0,
    overtime_hours DECIMAL(6,2) DEFAULT 0.00,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id),
    UNIQUE KEY uq_emp_month (emp_id, pay_month)
);

-- ============================================================
-- LEAVE MANAGEMENT
-- ============================================================
CREATE TABLE leave_types (
    leave_type_id  INT AUTO_INCREMENT PRIMARY KEY,
    type_name      VARCHAR(50)  NOT NULL UNIQUE,   -- Casual, Sick, Earned, etc.
    days_per_year  INT          NOT NULL,
    is_paid        BOOLEAN      DEFAULT TRUE,
    carry_forward  BOOLEAN      DEFAULT FALSE
);

CREATE TABLE leave_requests (
    request_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    leave_type_id  INT          NOT NULL,
    from_date      DATE         NOT NULL,
    to_date        DATE         NOT NULL,
    total_days     INT          NOT NULL,
    reason         TEXT,
    status         ENUM('Pending','Approved','Rejected','Cancelled') DEFAULT 'Pending',
    approved_by    INT,
    approved_at    DATETIME,
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (emp_id)        REFERENCES employees(emp_id),
    FOREIGN KEY (leave_type_id) REFERENCES leave_types(leave_type_id),
    FOREIGN KEY (approved_by)   REFERENCES employees(emp_id)
);

-- Leave balance per employee per year
CREATE TABLE leave_balance (
    balance_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    leave_type_id  INT          NOT NULL,
    year           YEAR         NOT NULL,
    entitled_days  INT          DEFAULT 0,
    used_days      INT          DEFAULT 0,
    remaining_days INT          GENERATED ALWAYS AS (entitled_days - used_days) STORED,
    FOREIGN KEY (emp_id)        REFERENCES employees(emp_id),
    FOREIGN KEY (leave_type_id) REFERENCES leave_types(leave_type_id),
    UNIQUE KEY uq_emp_type_year (emp_id, leave_type_id, year)
);

-- ============================================================
-- BENEFITS / BONUSES
-- ============================================================
CREATE TABLE benefits (
    benefit_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    benefit_type   VARCHAR(80)  NOT NULL,          -- Health Insurance, Bonus, etc.
    amount         DECIMAL(12,2) DEFAULT 0.00,
    pay_month      DATE,
    description    TEXT,
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id)
);

-- ============================================================
-- PAYROLL / PAYSLIPS
-- ============================================================
CREATE TABLE payroll (
    payroll_id     INT AUTO_INCREMENT PRIMARY KEY,
    emp_id         INT          NOT NULL,
    pay_month      DATE         NOT NULL,          -- First day of that month
    gross_earnings DECIMAL(12,2) NOT NULL,
    total_deductions DECIMAL(12,2) DEFAULT 0.00,
    net_salary     DECIMAL(12,2) GENERATED ALWAYS AS (gross_earnings - total_deductions) STORED,
    overtime_pay   DECIMAL(10,2) DEFAULT 0.00,
    bonus          DECIMAL(10,2) DEFAULT 0.00,
    arrears        DECIMAL(10,2) DEFAULT 0.00,
    loss_of_pay    DECIMAL(10,2) DEFAULT 0.00,
    status         ENUM('Draft','Processed','Paid','Cancelled') DEFAULT 'Draft',
    processed_at   DATETIME,
    payment_date   DATE,
    payment_mode   ENUM('Bank Transfer','Cash','Cheque') DEFAULT 'Bank Transfer',
    remarks        TEXT,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id),
    UNIQUE KEY uq_emp_month (emp_id, pay_month)
);

-- ============================================================
-- AUDIT / TRANSACTION LOG (all events logged here)
-- ============================================================
CREATE TABLE audit_log (
    log_id         INT AUTO_INCREMENT PRIMARY KEY,
    event_type     VARCHAR(80)  NOT NULL,
    table_name     VARCHAR(60),
    record_id      INT,
    emp_id         INT,
    old_value      TEXT,
    new_value      TEXT,
    description    TEXT,
    triggered_by   VARCHAR(100) DEFAULT 'SYSTEM',
    created_at     DATETIME     DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (emp_id) REFERENCES employees(emp_id)
);

-- ============================================================
-- BANK FILE EXPORT RECORDS
-- ============================================================
CREATE TABLE bank_files (
    file_id        INT AUTO_INCREMENT PRIMARY KEY,
    pay_month      DATE         NOT NULL,
    file_name      VARCHAR(200),
    total_amount   DECIMAL(15,2),
    employee_count INT,
    generated_at   DATETIME     DEFAULT CURRENT_TIMESTAMP,
    generated_by   VARCHAR(100),
    status         ENUM('Generated','Submitted','Processed') DEFAULT 'Generated'
);
