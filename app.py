"""
Salary Management System - Python Backend (Flask REST API)
Run: pip install flask flask-cors mysql-connector-python
     python app.py
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
import mysql.connector
from datetime import datetime, date
import json
import os

app = Flask(__name__)
CORS(app)

# ── Database Configuration ──────────────────────────────────────────────────
DB_CONFIG = {
    "host":     os.getenv("DB_HOST", "localhost"),
    "port":     int(os.getenv("DB_PORT", 3306)),
    "user":     os.getenv("DB_USER", "root"),
    "password": os.getenv("DB_PASSWORD", "password"),
    "database": "salary_management",
}


def get_conn():
    return mysql.connector.connect(**DB_CONFIG)


def row_to_dict(cursor, row):
    """Convert a DB row tuple to a dict using cursor description."""
    return {cursor.description[i][0]: (
        v.isoformat() if isinstance(v, (datetime, date)) else v
    ) for i, v in enumerate(row)}


def query(sql, params=None, fetch_one=False):
    conn = get_conn()
    cur = conn.cursor()
    cur.execute(sql, params or ())
    if fetch_one:
        row = cur.fetchone()
        result = row_to_dict(cur, row) if row else None
    else:
        rows = cur.fetchall()
        result = [row_to_dict(cur, r) for r in rows]
    conn.close()
    return result


def execute(sql, params=None):
    conn = get_conn()
    cur = conn.cursor()
    cur.execute(sql, params or ())
    conn.commit()
    last_id = cur.lastrowid
    conn.close()
    return last_id


# ── Generic response helpers ─────────────────────────────────────────────────
def ok(data=None, message="Success"):
    return jsonify({"status": "ok", "message": message, "data": data})


def err(message, code=400):
    return jsonify({"status": "error", "message": message}), code


# ============================================================
# DEPARTMENT ENDPOINTS
# ============================================================
@app.route("/api/departments", methods=["GET"])
def list_departments():
    rows = query("""
        SELECT d.*, CONCAT(e.first_name,' ',e.last_name) AS manager_name,
               COUNT(emp.emp_id) AS headcount
        FROM departments d
        LEFT JOIN employees e ON e.emp_id = d.manager_id
        LEFT JOIN employees emp ON emp.dept_id = d.dept_id AND emp.status = 'Active'
        GROUP BY d.dept_id
    """)
    return ok(rows)


@app.route("/api/departments/<int:dept_id>", methods=["GET"])
def get_department(dept_id):
    row = query("SELECT * FROM departments WHERE dept_id = %s", (dept_id,), fetch_one=True)
    return ok(row) if row else err("Department not found", 404)


@app.route("/api/departments", methods=["POST"])
def create_department():
    data = request.json
    last_id = execute(
        "INSERT INTO departments (dept_name, dept_code, location, budget) VALUES (%s,%s,%s,%s)",
        (data["dept_name"], data["dept_code"], data.get("location"), data.get("budget", 0))
    )
    return ok({"dept_id": last_id}, "Department created"), 201


# ============================================================
# EMPLOYEE ENDPOINTS
# ============================================================
@app.route("/api/employees", methods=["GET"])
def list_employees():
    dept = request.args.get("dept_id")
    status = request.args.get("status", "Active")
    sql = """
        SELECT e.emp_id, e.emp_code, CONCAT(e.first_name,' ',e.last_name) AS name,
               e.email, e.designation, e.status, d.dept_name, jg.grade_name,
               e.date_joined, ss.gross_salary
        FROM employees e
        JOIN departments d ON d.dept_id = e.dept_id
        LEFT JOIN job_grades jg ON jg.grade_id = e.grade_id
        LEFT JOIN salary_structures ss ON ss.emp_id = e.emp_id
        WHERE e.status = %s
    """
    params = [status]
    if dept:
        sql += " AND e.dept_id = %s"
        params.append(dept)
    sql += " ORDER BY e.emp_code"
    return ok(query(sql, params))


@app.route("/api/employees/<int:emp_id>", methods=["GET"])
def get_employee(emp_id):
    row = query("""
        SELECT e.*, d.dept_name, jg.grade_name,
               ss.basic_salary, ss.hra, ss.transport_allowance, ss.medical_allowance,
               ss.special_allowance, ss.lta, ss.food_allowance, ss.gross_salary
        FROM employees e
        JOIN departments d ON d.dept_id = e.dept_id
        LEFT JOIN job_grades jg ON jg.grade_id = e.grade_id
        LEFT JOIN salary_structures ss ON ss.emp_id = e.emp_id
        WHERE e.emp_id = %s
    """, (emp_id,), fetch_one=True)
    return ok(row) if row else err("Employee not found", 404)


@app.route("/api/employees", methods=["POST"])
def create_employee():
    d = request.json
    last_id = execute("""
        INSERT INTO employees (emp_code, first_name, last_name, email, phone,
            date_of_birth, gender, dept_id, grade_id, designation,
            employment_type, date_joined, bank_account, bank_name, ifsc_code, pan_number)
        VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)
    """, (
        d["emp_code"], d["first_name"], d["last_name"], d["email"],
        d.get("phone"), d.get("date_of_birth"), d.get("gender"),
        d["dept_id"], d.get("grade_id"), d.get("designation"),
        d.get("employment_type", "Full-Time"), d["date_joined"],
        d.get("bank_account"), d.get("bank_name"), d.get("ifsc_code"), d.get("pan_number")
    ))
    # trg_new_employee_added fires automatically in MySQL
    return ok({"emp_id": last_id}, "Employee created"), 201


@app.route("/api/employees/<int:emp_id>", methods=["PUT"])
def update_employee(emp_id):
    d = request.json
    execute("""
        UPDATE employees SET first_name=%s, last_name=%s, email=%s, phone=%s,
            dept_id=%s, grade_id=%s, designation=%s, status=%s
        WHERE emp_id=%s
    """, (d["first_name"], d["last_name"], d["email"], d.get("phone"),
          d["dept_id"], d.get("grade_id"), d.get("designation"), d.get("status","Active"), emp_id))
    return ok(message="Employee updated")


# ============================================================
# SALARY STRUCTURE ENDPOINTS
# ============================================================
@app.route("/api/salary/<int:emp_id>", methods=["GET"])
def get_salary(emp_id):
    row = query("SELECT * FROM salary_structures WHERE emp_id = %s", (emp_id,), fetch_one=True)
    return ok(row) if row else err("Salary structure not found", 404)


@app.route("/api/salary/<int:emp_id>", methods=["PUT"])
def update_salary(emp_id):
    d = request.json
    execute("""
        UPDATE salary_structures SET basic_salary=%s, hra=%s, transport_allowance=%s,
            medical_allowance=%s, special_allowance=%s, lta=%s, food_allowance=%s,
            pf_contribution=%s, effective_from=%s
        WHERE emp_id=%s
    """, (
        d["basic_salary"], d.get("hra", 0), d.get("transport_allowance", 0),
        d.get("medical_allowance", 0), d.get("special_allowance", 0),
        d.get("lta", 0), d.get("food_allowance", 0), d.get("pf_contribution", 0),
        d.get("effective_from", date.today().isoformat()), emp_id
    ))
    # trg_salary_changed fires automatically
    return ok(message="Salary updated")


@app.route("/api/salary/<int:emp_id>/history", methods=["GET"])
def salary_history(emp_id):
    rows = query(
        "SELECT * FROM salary_history WHERE emp_id=%s ORDER BY changed_at DESC",
        (emp_id,)
    )
    return ok(rows)


# ============================================================
# ATTENDANCE ENDPOINTS
# ============================================================
@app.route("/api/attendance", methods=["POST"])
def mark_attendance():
    d = request.json
    execute("""
        INSERT INTO attendance (emp_id, att_date, check_in, check_out, status, remarks)
        VALUES (%s,%s,%s,%s,%s,%s)
        ON DUPLICATE KEY UPDATE check_in=%s, check_out=%s, status=%s, remarks=%s
    """, (
        d["emp_id"], d["att_date"], d.get("check_in"), d.get("check_out"),
        d.get("status", "Present"), d.get("remarks"),
        d.get("check_in"), d.get("check_out"), d.get("status", "Present"), d.get("remarks")
    ))
    return ok(message="Attendance marked")


@app.route("/api/attendance/<int:emp_id>", methods=["GET"])
def get_attendance(emp_id):
    month = request.args.get("month", date.today().strftime("%Y-%m-01"))
    rows = query("""
        SELECT * FROM attendance
        WHERE emp_id=%s AND DATE_FORMAT(att_date,'%%Y-%%m') = DATE_FORMAT(%s,'%%Y-%%m')
        ORDER BY att_date
    """, (emp_id, month))
    summary = query(
        "SELECT * FROM attendance_summary WHERE emp_id=%s AND pay_month=%s",
        (emp_id, month), fetch_one=True
    )
    return ok({"records": rows, "summary": summary})


# ============================================================
# LEAVE ENDPOINTS
# ============================================================
@app.route("/api/leaves", methods=["POST"])
def apply_leave():
    d = request.json
    last_id = execute("""
        INSERT INTO leave_requests (emp_id, leave_type_id, from_date, to_date, total_days, reason)
        VALUES (%s,%s,%s,%s,%s,%s)
    """, (d["emp_id"], d["leave_type_id"], d["from_date"], d["to_date"],
          d["total_days"], d.get("reason")))
    return ok({"request_id": last_id}, "Leave applied"), 201


@app.route("/api/leaves/<int:request_id>/approve", methods=["PUT"])
def approve_leave(request_id):
    d = request.json
    execute("""
        UPDATE leave_requests SET status='Approved', approved_by=%s, approved_at=NOW()
        WHERE request_id=%s
    """, (d["approved_by"], request_id))
    # trg_leave_approved fires automatically
    return ok(message="Leave approved")


@app.route("/api/leaves/<int:request_id>/reject", methods=["PUT"])
def reject_leave(request_id):
    execute("UPDATE leave_requests SET status='Rejected' WHERE request_id=%s", (request_id,))
    return ok(message="Leave rejected")


@app.route("/api/leaves/balance/<int:emp_id>", methods=["GET"])
def leave_balance(emp_id):
    rows = query("""
        SELECT lb.*, lt.type_name, lt.is_paid
        FROM leave_balance lb
        JOIN leave_types lt ON lt.leave_type_id = lb.leave_type_id
        WHERE lb.emp_id=%s AND lb.year = YEAR(CURDATE())
    """, (emp_id,))
    return ok(rows)


# ============================================================
# PAYROLL ENDPOINTS
# ============================================================
@app.route("/api/payroll/generate", methods=["POST"])
def generate_payroll():
    d = request.json
    conn = get_conn()
    cur = conn.cursor()
    cur.callproc("sp_generate_payroll", [d["pay_month"]])
    result = None
    for r in cur.stored_results():
        result = r.fetchall()
    conn.close()
    return ok(message=f"Payroll generated for {d['pay_month']}")


@app.route("/api/payroll/<string:pay_month>", methods=["GET"])
def get_payroll(pay_month):
    rows = query("""
        SELECT p.*, CONCAT(e.first_name,' ',e.last_name) AS emp_name,
               e.emp_code, d.dept_name
        FROM payroll p
        JOIN employees e ON e.emp_id = p.emp_id
        JOIN departments d ON d.dept_id = e.dept_id
        WHERE p.pay_month = %s
        ORDER BY d.dept_name, e.emp_code
    """, (pay_month + "-01",))
    return ok(rows)


@app.route("/api/payroll/<int:emp_id>/payslip/<string:pay_month>", methods=["GET"])
def get_payslip(emp_id, pay_month):
    conn = get_conn()
    cur = conn.cursor()
    cur.callproc("sp_get_payslip", [emp_id, pay_month + "-01"])
    result = None
    for r in cur.stored_results():
        rows = r.fetchall()
        result = [row_to_dict(r, row) for row in rows]
    conn.close()
    return ok(result[0] if result else None)


@app.route("/api/payroll/<int:payroll_id>/status", methods=["PUT"])
def update_payroll_status(payroll_id):
    d = request.json
    execute(
        "UPDATE payroll SET status=%s, payment_date=%s WHERE payroll_id=%s",
        (d["status"], d.get("payment_date"), payroll_id)
    )
    return ok(message="Payroll status updated")


# ============================================================
# REPORTS ENDPOINTS
# ============================================================
@app.route("/api/reports/dept-salary/<string:pay_month>", methods=["GET"])
def dept_salary_report(pay_month):
    conn = get_conn()
    cur = conn.cursor()
    cur.callproc("sp_dept_salary_report", [pay_month + "-01"])
    result = []
    for r in cur.stored_results():
        rows = r.fetchall()
        result = [row_to_dict(r, row) for row in rows]
    conn.close()
    return ok(result)


@app.route("/api/reports/audit-log", methods=["GET"])
def audit_log():
    limit = request.args.get("limit", 50)
    event = request.args.get("event_type")
    sql = "SELECT * FROM audit_log"
    params = []
    if event:
        sql += " WHERE event_type = %s"
        params.append(event)
    sql += f" ORDER BY created_at DESC LIMIT {int(limit)}"
    return ok(query(sql, params))


@app.route("/api/reports/salary-summary", methods=["GET"])
def salary_summary():
    rows = query("""
        SELECT
            (SELECT COUNT(*) FROM employees WHERE status='Active') AS total_employees,
            (SELECT COUNT(*) FROM departments) AS total_departments,
            (SELECT SUM(gross_salary) FROM salary_structures ss
             JOIN employees e ON e.emp_id=ss.emp_id WHERE e.status='Active') AS total_gross_ctc,
            (SELECT SUM(net_salary) FROM payroll
             WHERE pay_month = DATE_FORMAT(CURDATE(),'%%Y-%%m-01')) AS current_month_payout,
            (SELECT COUNT(*) FROM leave_requests WHERE status='Pending') AS pending_leaves
        FROM DUAL
    """, fetch_one=True)
    return ok(rows)


# ============================================================
# BANK FILE
# ============================================================
@app.route("/api/bank-file/generate", methods=["POST"])
def generate_bank_file():
    d = request.json
    conn = get_conn()
    cur = conn.cursor()
    cur.callproc("sp_generate_bank_file", [d["pay_month"] + "-01", d.get("user", "admin")])
    result = []
    for r in cur.stored_results():
        rows = r.fetchall()
        result = [row_to_dict(r, row) for row in rows]
    conn.close()
    return ok(result, "Bank file generated")


if __name__ == "__main__":
    app.run(debug=True, host="0.0.0.0", port=5000)
