# Cypraon ERP — Unified Setup (Phase 1 + Phase 2 Combined)

Single unified Docker image and Compose stack for **Cypraon Private Limited**, running all Phase 1 and Phase 2 apps together:
- **Frappe Framework** (`version-16`)
- **ERPNext** (`version-16`) — Accounts, Selling, Projects, Buying, Assets
- **Payments** (`version-16`) — Razorpay / Stripe / UPI integration
- **India Compliance** (`version-16`) — GST, e-Invoicing, TDS, GSTR-1/2B/3B
- **Frappe HR (`hrms`)** (`version-16`) — Attendance, Leave, India Payroll, Expense Claims
- **Frappe CRM (`crm`)** (`version-16`) — Consulting & Engineering Sales Pipeline
- **Frappe WhatsApp (`frappe_whatsapp`)** — Automated WhatsApp client notifications

## Files
- [Containerfile](file:///f:/CYPRAON_ERP/cypraon-erp/Containerfile) — Single image build (`cypraon-erp:latest`) layered on `frappe/erpnext:v16.62.0`.
- [compose.yaml](file:///f:/CYPRAON_ERP/cypraon-erp/compose.yaml) — Unified stack (MariaDB 11.8, Redis, Backend, Workers, Scheduler, Websocket, Nginx).
- [.env](file:///f:/CYPRAON_ERP/cypraon-erp/.env) — Site name (`cypraon.localhost`), port (`8081`), and default credentials.
- [setup.ps1](file:///f:/CYPRAON_ERP/cypraon-erp/setup.ps1) — One-command build & launch script using WSL2 native Docker Engine.

## How to Run
```powershell
cd f:\CYPRAON_ERP\cypraon-erp
.\setup.ps1
```
Then open **http://localhost:8081** (or **http://localhost:8081/crm** for Frappe CRM) and log in with `Administrator` / `admin`.
