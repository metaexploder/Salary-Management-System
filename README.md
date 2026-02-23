# 💰 SalaryOS — Salary Management Database System

A complete, production-ready Salary Management System with MySQL database, Python/Flask backend REST API, and a modern single-page web frontend.

---

## 📁 Project Structure

```
salary_management/
├── sql/
│   ├── 01_schema.sql            ← All table definitions
│   ├── 02_triggers_procedures.sql ← 5 triggers + 5 stored procedures
│   └── 03_seed_data.sql         ← Sample employees, departments, salaries
├── backend/
│   ├── app.py                   ← Flask REST API
│   └── requirements.txt
└── frontend/
    └── index.html               ← Full SPA web interface
```

---

## 🗄️ Database Schema

### Tables (12 total)

| Table | Description |
|-------|-------------|
| `departments` | Org departments with manager FK |
| `job_grades` | Pay bands (L1–Director) |
| `employees` | Core employee records |
| `salary_structures` | CTC components per employee |
| `salary_history` | Historical salary changes |
| `tax_slabs` | Income tax slabs (Old/New regime) |
| `deductions` | Monthly deductions per employee |
| `attendance` | Daily attendance records |
| `attendance_summary` | Monthly attendance aggregates |
| `leave_types` | Leave categories & entitlements |
| `leave_requests` | Leave applications & approvals |
| `leave_balance` | Per-employee leave balance |
| `benefits` | Bonuses & benefits |
| `payroll` | Monthly payroll records |
| `audit_log` | All system events (trigger log) |
| `bank_files` | Bank payment file records |

### Entity Relationships
```
departments ──< employees >── job_grades
employees ──< salary_structures
employees ──< deductions
employees ──< attendance >── attendance_summary
employees ──< leave_requests >── leave_types
employees ──< leave_balance >── leave_types
employees ──< payroll
employees ──< benefits
employees ──< audit_log
```

---

## ⚡ Triggers (5 Total)

| Trigger | Event | Action |
|---------|-------|--------|
| `trg_new_employee_added` | INSERT on employees | Logs event + auto-creates leave balances for all leave types |
| `trg_salary_changed` | UPDATE on salary_structures | Saves old salary to history table, logs change |
| `trg_leave_approved` | UPDATE on leave_requests | Deducts from leave balance, inserts attendance rows, logs event |
| `trg_payroll_transaction_insert` | INSERT on payroll | Logs new payroll creation |
| `trg_payroll_transaction_update` | UPDATE on payroll | Logs status changes (Draft → Processed → Paid) |
| `trg_attendance_insert` | INSERT on attendance | Updates monthly summary, logs absences |

---

## 🔧 Stored Procedures (5 Total)

| Procedure | Description |
|-----------|-------------|
| `sp_generate_payroll(pay_month)` | Auto-calculates payroll for all active employees including LOP, PF, ESI, PT |
| `sp_get_payslip(emp_id, pay_month)` | Returns complete payslip data |
| `sp_generate_bank_file(pay_month, user)` | Creates bank transfer file record |
| `sp_dept_salary_report(pay_month)` | Department-wise salary analytics |

---

## 🚀 Setup Instructions

### 1. Database Setup
```bash
mysql -u root -p < sql/01_schema.sql
mysql -u root -p salary_management < sql/02_triggers_procedures.sql
mysql -u root -p salary_management < sql/03_seed_data.sql
```

### 2. Backend (Python/Flask)
```bash
cd backend
pip install -r requirements.txt

# Set environment variables
export DB_HOST=localhost
export DB_USER=root
export DB_PASSWORD=yourpassword

python app.py
# API runs at http://localhost:5000
```

### 3. Frontend
```bash
# Simply open in browser — no build step needed
open frontend/index.html

# Or serve with Python:
cd frontend
python -m http.server 8080
```

> **Note:** The frontend works in demo mode with mock data even without the backend.
> To use live data, ensure the Flask API is running at `http://localhost:5000`.

---

## 🌐 REST API Endpoints

### Employees
- `GET    /api/employees` — List all employees (filter by dept_id, status)
- `GET    /api/employees/:id` — Employee details
- `POST   /api/employees` — Add employee *(fires `trg_new_employee_added`)*
- `PUT    /api/employees/:id` — Update employee

### Salary
- `GET    /api/salary/:emp_id` — Get salary structure
- `PUT    /api/salary/:emp_id` — Update salary *(fires `trg_salary_changed`)*
- `GET    /api/salary/:emp_id/history` — Salary change history

### Attendance
- `POST   /api/attendance` — Mark attendance *(fires `trg_attendance_insert`)*
- `GET    /api/attendance/:emp_id?month=YYYY-MM` — Get attendance records

### Leaves
- `POST   /api/leaves` — Apply for leave
- `PUT    /api/leaves/:id/approve` — Approve *(fires `trg_leave_approved`)*
- `PUT    /api/leaves/:id/reject` — Reject
- `GET    /api/leaves/balance/:emp_id` — Leave balance

### Payroll
- `POST   /api/payroll/generate` — Run payroll *(fires `trg_payroll_transaction_insert`)*
- `GET    /api/payroll/:pay_month` — Get payroll list
- `GET    /api/payroll/:emp_id/payslip/:pay_month` — Get payslip
- `PUT    /api/payroll/:id/status` — Update status *(fires `trg_payroll_transaction_update`)*

### Reports
- `GET    /api/reports/dept-salary/:pay_month` — Department salary report
- `GET    /api/reports/audit-log` — System audit log
- `GET    /api/reports/salary-summary` — Dashboard summary stats
- `POST   /api/bank-file/generate` — Generate bank file

---

## 🎨 Frontend Features

- **Dashboard** — Stats, dept salary chart, live activity feed
- **Employee Directory** — Full table with search, add/edit
- **Salary Structures** — View/edit CTC components
- **Monthly Payroll** — Generate, process, view all employees
- **Payslip Generator** — Formatted payslip with all calculations
- **Attendance** — Mark daily attendance, view monthly records
- **Leave Management** — Apply, approve/reject, view balance
- **Reports** — Department-wise salary analytics
- **Audit Log** — All trigger events with filtering

---

## 💡 Salary Calculation Logic

```
Gross CTC = Basic + HRA + Transport + Medical + Special + LTA + Food

PF Employee     = 12% of Basic
ESI Employee    = 0.75% of Gross (if Gross ≤ ₹21,000)
Professional Tax = ₹0 / ₹150 / ₹200 (based on slab)
LOP             = (Gross / Working Days) × Days Absent

Net Salary = Gross - PF - ESI - PT - LOP - TDS - Loan Deductions
```
