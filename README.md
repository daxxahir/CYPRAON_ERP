# Cypraon ERP — Unified Setup (Phase 1 + Phase 2 Combined)

Single unified Docker image and Compose stack for **Cypraon Private Limited**, running all Phase 1 and Phase 2 apps together:
- **Frappe Framework** (`version-16`)
- **ERPNext** (`version-16`) — Accounts, Selling, Projects, Buying, Assets
- **Payments** (`version-16`) — Razorpay / Stripe / UPI integration
- **India Compliance** (`version-16`) — GST, e-Invoicing, TDS, GSTR-1/2B/3B
- **Frappe HR (`hrms`)** (`version-16`) — Attendance, Leave, India Payroll, Expense Claims
- **Frappe CRM (`crm`)** (`version-16`) — Consulting & Engineering Sales Pipeline
- **Frappe WhatsApp (`frappe_whatsapp`)** — Automated WhatsApp client notifications

## Project Structure
```text
F:\CYPRAON_ERP\
├── .env                  # Site name (cypraon.localhost), port (8081), default credentials
├── compose.yaml          # Unified stack (MariaDB, Redis, Backend, Workers, Flow, Nginx)
├── Containerfile         # Single image build (cypraon-erp:latest)
├── setup.ps1             # One-command build & launch script (WSL2 native Docker)
├── README.md
├── apps\                 # All Frappe apps & UI source folders (separated)
│   ├── crm\
│   ├── erpnext\
│   ├── frappe\
│   ├── frappe_ui\
│   ├── frappe_whatsapp\
│   ├── hrms\
│   ├── india_compliance\
│   └── payments\
└── docker\               # Upstream frappe_docker reference
    └── frappe_docker\
```

## Files
- [Containerfile](file:///f:/CYPRAON_ERP/Containerfile) — Builds all Phase 1 + Phase 2 apps into `cypraon-erp:latest`.
- [compose.yaml](file:///f:/CYPRAON_ERP/compose.yaml) — Full stack (`cypraon-erp`).
- [.env](file:///f:/CYPRAON_ERP/.env) — Environment variables.
- [bench start](file:///f:/CYPRAON_ERP/setup.ps1) — Build & launch script.
- [start.ps1](file:///f:/CYPRAON_ERP/start.ps1) / [stop.ps1](file:///f:/CYPRAON_ERP/stop.ps1) / [bench.ps1](file:///f:/CYPRAON_ERP/bench.ps1) — Everyday project control (`.\bench start|stop|status`).
- [BLUEPRINT.md](file:///f:/CYPRAON_ERP/BLUEPRINT.md) — Architecture, Docker/WSL2 fundamentals, and cloning checklist.

## How to Run
- **Start whole project (like `bench start`):**
  ```powershell
  cd f:\CYPRAON_ERP
  .\bench start
  ```
  *(Or `.\start.ps1` — in Command Prompt inside `f:\CYPRAON_ERP`, `bench start` also works directly.)*
- **Stop / Restart / Status:**
  ```powershell
  .\bench stop
  .\bench restart
  .\bench status
  ```
- **Run any Frappe bench command inside the container:**
  ```powershell
  .\bench --site cypraon.localhost list-apps
  .\bench --site cypraon.localhost migrate
  ```
- **Full rebuild + fresh site setup:**
  ```powershell
  .\setup.ps1
  ```
Then open **http://cypraon.localhost:8081/desk** (or **http://cypraon.localhost:8081/crm** for Frappe CRM) and log in with `Administrator` / `admin`.
