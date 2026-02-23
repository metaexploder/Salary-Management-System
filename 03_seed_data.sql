-- ============================================================
-- SALARY MANAGEMENT DATABASE - Seed / Sample Data
-- ============================================================
USE salary_management;

-- Job Grades
INSERT INTO job_grades (grade_name, min_salary, max_salary) VALUES
('Intern',    10000,  25000),
('L1',        25000,  50000),
('L2',        50000,  90000),
('L3',        90000, 150000),
('Manager',  150000, 300000),
('Director', 300000, 600000);

-- Leave Types
INSERT INTO leave_types (type_name, days_per_year, is_paid, carry_forward) VALUES
('Casual Leave',  12, TRUE,  FALSE),
('Sick Leave',     7, TRUE,  FALSE),
('Earned Leave',  15, TRUE,  TRUE),
('Maternity',    180, TRUE,  FALSE),
('Paternity',      7, TRUE,  FALSE),
('Unpaid Leave',   0, FALSE, FALSE);

-- Departments (manager_id added after employees)
INSERT INTO departments (dept_name, dept_code, location, budget) VALUES
('Human Resources',   'HR',   'Mumbai',    5000000),
('Engineering',       'ENG',  'Bangalore', 25000000),
('Finance',           'FIN',  'Mumbai',    8000000),
('Marketing',         'MKT',  'Delhi',     6000000),
('Operations',        'OPS',  'Pune',      7000000);

-- Employees
INSERT INTO employees (emp_code, first_name, last_name, email, phone, date_of_birth, gender,
                       dept_id, grade_id, designation, date_joined, bank_account, bank_name, ifsc_code, pan_number)
VALUES
('EMP001', 'Arjun',   'Sharma',  'arjun.sharma@company.com',  '9876543210', '1988-04-12', 'Male',   1, 5, 'HR Manager',         '2018-06-01', '001234567890', 'HDFC Bank', 'HDFC0001234', 'ABCDE1234F'),
('EMP002', 'Priya',   'Verma',   'priya.verma@company.com',   '9876543211', '1992-08-25', 'Female', 2, 5, 'Engineering Manager', '2019-03-15', '001234567891', 'ICICI Bank','ICIC0001234', 'BCDEF2345G'),
('EMP003', 'Rohit',   'Gupta',   'rohit.gupta@company.com',   '9876543212', '1995-01-30', 'Male',   2, 3, 'Senior Developer',   '2020-07-01', '001234567892', 'SBI',       'SBIN0001234', 'CDEFG3456H'),
('EMP004', 'Sneha',   'Patel',   'sneha.patel@company.com',   '9876543213', '1993-11-15', 'Female', 3, 4, 'Finance Lead',       '2019-09-01', '001234567893', 'Axis Bank', 'UTIB0001234', 'DEFGH4567I'),
('EMP005', 'Vikram',  'Singh',   'vikram.singh@company.com',  '9876543214', '1990-06-20', 'Male',   2, 3, 'Senior Developer',   '2021-01-10', '001234567894', 'HDFC Bank', 'HDFC0001235', 'EFGHI5678J'),
('EMP006', 'Ananya',  'Iyer',    'ananya.iyer@company.com',   '9876543215', '1997-03-08', 'Female', 4, 2, 'Marketing Executive','2022-06-01', '001234567895', 'Kotak Bank','KKBK0001234', 'FGHIJ6789K'),
('EMP007', 'Karan',   'Mehta',   'karan.mehta@company.com',   '9876543216', '1996-09-14', 'Male',   2, 2, 'Junior Developer',   '2023-01-15', '001234567896', 'ICICI Bank','ICIC0001235', 'GHIJK7890L'),
('EMP008', 'Divya',   'Nair',    'divya.nair@company.com',    '9876543217', '1991-12-28', 'Female', 5, 4, 'Operations Lead',    '2018-11-01', '001234567897', 'SBI',       'SBIN0001235', 'HIJKL8901M');

-- Set department managers
UPDATE departments SET manager_id = 1 WHERE dept_code = 'HR';
UPDATE departments SET manager_id = 2 WHERE dept_code = 'ENG';
UPDATE departments SET manager_id = 4 WHERE dept_code = 'FIN';
UPDATE departments SET manager_id = 6 WHERE dept_code = 'MKT';
UPDATE departments SET manager_id = 8 WHERE dept_code = 'OPS';

-- Tax Slabs (New Regime 2024-25)
INSERT INTO tax_slabs (financial_year, income_from, income_to, tax_rate, regime) VALUES
('2024-25',       0,  300000,  0.00, 'New'),
('2024-25',  300001,  600000,  5.00, 'New'),
('2024-25',  600001,  900000, 10.00, 'New'),
('2024-25',  900001, 1200000, 15.00, 'New'),
('2024-25', 1200001, 1500000, 20.00, 'New'),
('2024-25', 1500001,    NULL, 30.00, 'New');

-- Salary Structures
INSERT INTO salary_structures (emp_id, basic_salary, hra, transport_allowance, medical_allowance,
                               special_allowance, lta, food_allowance, pf_contribution, esi_contribution, effective_from)
VALUES
(1, 80000, 32000, 3200, 1250, 15000, 5000, 2000, 9600, 0,    '2023-01-01'),  -- HR Manager
(2, 90000, 36000, 3600, 1250, 18000, 6000, 2000, 10800, 0,   '2023-01-01'),  -- Eng Manager
(3, 55000, 22000, 2200, 1250, 10000, 3000, 1500, 6600, 0,    '2023-01-01'),  -- Sr Developer
(4, 65000, 26000, 2600, 1250, 12000, 4000, 1500, 7800, 0,    '2023-01-01'),  -- Finance Lead
(5, 58000, 23200, 2320, 1250, 10500, 3000, 1500, 6960, 0,    '2023-01-01'),  -- Sr Developer
(6, 35000, 14000, 1400, 1250,  6000, 2000, 1200, 4200, 262.5,'2023-01-01'),  -- Mktg Exec
(7, 28000, 11200, 1120, 1250,  4500, 1500, 1000, 3360, 210,  '2023-06-01'),  -- Jr Developer
(8, 62000, 24800, 2480, 1250, 11000, 3500, 1500, 7440, 0,    '2023-01-01');  -- Ops Lead

-- Leave Balances (current year - supplement auto-created ones)
INSERT IGNORE INTO leave_balance (emp_id, leave_type_id, year, entitled_days, used_days)
SELECT e.emp_id, lt.leave_type_id, YEAR(CURDATE()), lt.days_per_year, 0
FROM employees e CROSS JOIN leave_types lt;

-- Sample Attendance (current month excerpt)
INSERT IGNORE INTO attendance (emp_id, att_date, check_in, check_out, status) VALUES
(1, CURDATE() - INTERVAL 2 DAY, '09:00', '18:00', 'Present'),
(1, CURDATE() - INTERVAL 1 DAY, '09:15', '18:10', 'Present'),
(2, CURDATE() - INTERVAL 2 DAY, '09:30', '19:00', 'Present'),
(2, CURDATE() - INTERVAL 1 DAY, '09:00', '18:30', 'WFH'),
(3, CURDATE() - INTERVAL 2 DAY, '10:00', '18:00', 'Present'),
(3, CURDATE() - INTERVAL 1 DAY, NULL,   NULL,    'Absent');

-- Benefits / Bonus
INSERT INTO benefits (emp_id, benefit_type, amount, pay_month, description) VALUES
(1, 'Annual Bonus',    16000, DATE_FORMAT(CURDATE(), '%Y-%m-01'), 'Annual performance bonus'),
(2, 'Annual Bonus',    18000, DATE_FORMAT(CURDATE(), '%Y-%m-01'), 'Annual performance bonus'),
(3, 'Project Bonus',    5500, DATE_FORMAT(CURDATE(), '%Y-%m-01'), 'Project completion bonus'),
(4, 'Annual Bonus',    13000, DATE_FORMAT(CURDATE(), '%Y-%m-01'), 'Annual performance bonus');
