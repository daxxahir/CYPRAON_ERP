# Cypraon ERP — Project Architecture & Replication Blueprint

Use this blueprint to build, run, and clone **Frappe / ERPNext v16** projects using the exact same single-image Docker architecture on **Windows + WSL2 (without Docker Desktop)**.

---

## 1. Architecture & Container Topology

All Frappe, ERPNext, custom apps, and Python/Node dependencies live inside **one unified container image** (`cypraon-erp:latest`), deployed as a **9-service runtime + 2 one-shot init jobs** stack in [compose.yaml](file:///f:/CYPRAON_ERP/compose.yaml).

```mermaid
flowchart LR
    Browser["Browser<br/>http://cypraon.localhost:8081"] --> Frontend["frontend (Nginx :8080 -> :8081)"]
    Frontend -->|HTTP /api, /desk, /crm| Backend["backend (Gunicorn :8000 + flow-server)"]
    Frontend -->|WebSocket /socket.io| WS["websocket (Node :9000)"]
    Frontend -->|Static files| SitesVol[("sites volume")]

    Backend -->|Unix socket flow.sock| FlowVol[("flow-server volume")]
    Backend --> DB[("db (MariaDB 11.8)")]
    Backend --> RedisCache[("redis-cache (Redis 6.2)")]
    Backend --> RedisQueue[("redis-queue (Redis 6.2)")]

    WS -->|Auth/Perm REST| Backend
    WS -->|Pub/Sub| RedisQueue

    QueueLong["queue-long (worker)"] --> DB
    QueueLong --> RedisQueue
    QueueLong --> FlowVol
    QueueShort["queue-short (worker)"] --> DB
    QueueShort --> RedisQueue
    QueueShort --> FlowVol
    Scheduler["scheduler (bench schedule)"] --> RedisQueue
    Scheduler --> DB
```

### Runtime Services (Always Running — `restart: unless-stopped`)
| Service | Image / Role | Key Responsibility |
| :--- | :--- | :--- |
| **`frontend`** | `cypraon-erp:latest` (`nginx-entrypoint.sh`) | Serves `/assets` from `sites` volume; proxies HTTP to `backend:8000` and WebSockets to `websocket:9000`; exposes host port `8081`. |
| **`backend`** | `cypraon-erp:latest` (`flow-server` + `start.sh`) | Starts `bench flow-server` on `flow.sock`, then runs Gunicorn (`:8000`). |
| **`websocket`** | `cypraon-erp:latest` (`node socketio.js`) | Real-time Socket.IO server (`:9000`) for Desk notifications and Flow live streaming. |
| **`queue-long`** | `cypraon-erp:latest` (`bench worker --queue long,default,short`) | Background jobs (heavy reports, emails, imports). |
| **`queue-short`** | `cypraon-erp:latest` (`bench worker --queue short,default`) | Fast background jobs. |
| **`scheduler`** | `cypraon-erp:latest` (`bench schedule`) | Cron/scheduled triggers for Frappe & ERPNext. |
| **`db`** | `mariadb:11.8` | Primary database (`utf8mb4`, `--innodb-snapshot-isolation=OFF`). |
| **`redis-cache`** | `redis:6.2-alpine` | Frappe cache & session store. |
| **`redis-queue`** | `redis:6.2-alpine` | RQ job queue & Socket.IO pub/sub broker. |

### One-Shot Init Services (`restart_policy: condition: none`)
| Service | Role |
| :--- | :--- |
| **`configurator`** | Writes `sites/apps.txt` and global keys into `sites/common_site_config.json` (`db_host`, `redis_*`, `socketio_port`, `webserver_host`, `webserver_port`). |
| **`create-site`** | Waits for `db` + Redis + `common_site_config.json`; creates `${SITE_NAME}` and installs all apps if `sites/${SITE_NAME}` does not exist yet. |

### Persistent Volumes
- **`db-data`**: MariaDB database files (`/var/lib/mysql`).
- **`sites`**: Site configs, uploaded files, and linked assets (`/home/frappe/frappe-bench/sites`).
- **`logs`**: Bench & container logs (`/home/frappe/frappe-bench/logs`).
- **`redis-queue-data`**: Persisted Redis job queue (`/data`).
- **`flow-server`**: Shared Unix socket & runtime state for `bench flow-server` (`/home/frappe/frappe-bench/flow-server`).

---

## 2. Ideal Project Folder Layout

Keep all orchestration/CLI files at the project root and all local app source repositories separated cleanly inside `apps/`:

```text
F:\CYPRAON_ERP\
├── .env                     # Image tag, SITE_NAME, passwords, HTTP_PORT
├── compose.yaml             # Single unified stack definition (name: cypraon-erp)
├── Containerfile            # Layered single-image build (Phase 1 + Phase 2)
├── setup.ps1                # Full first-time / rebuild + site initialization
├── start.ps1                # Everyday start (like `bench start`)
├── stop.ps1                 # Stop all containers (`docker compose down`)
├── bench.ps1                # Unified CLI wrapper (`.\bench start|stop|status|logs|<bench cmd>`)
├── bench.cmd                # CMD wrapper for `bench.ps1`
├── README.md                # Quick-start documentation
├── BLUEPRINT.md             # This architecture & replication guide
├── apps\                    # All app source code folders side-by-side
│   ├── crm\
│   ├── erpnext\
│   ├── frappe\
│   ├── frappe_ui\
│   ├── frappe_whatsapp\     # Local app copied directly into image at build time
│   ├── hrms\
│   ├── india_compliance\
│   └── payments\
└── docker\
    └── frappe_docker\       # Upstream frappe_docker reference
```

---

## 3. Core Structural Fundamentals ("Fundas")

### A. Running Docker on Windows Without Docker Desktop
Instead of Docker Desktop (which consumes heavy extra RAM), native `docker.io`, `docker-compose-v2`, and `docker-buildx` run directly inside **WSL2 (`Ubuntu`)** via `systemd`:
1. **Keep-Alive Daemon Rule:** Windows automatically shuts down the WSL2 VM ~8 seconds after the last `wsl.exe` command exits, which kills all running containers (`SIGTERM`).
   - **Solution:** [start.ps1](file:///f:/CYPRAON_ERP/start.ps1) and [setup.ps1](file:///f:/CYPRAON_ERP/setup.ps1) launch a zero-CPU hidden background process (`wsl.exe -d Ubuntu -u root -e sleep infinity`) if one isn't already running.
2. **Linux Build Context Rule (No DrvFs Timeouts):** Running `docker build` directly against `/mnt/f/...` (Windows 9P/DrvFs mount) can stall BuildKit (`context deadline exceeded`).
   - **Solution:** [setup.ps1](file:///f:/CYPRAON_ERP/setup.ps1) copies `Containerfile` and local apps (`apps/frappe_whatsapp`) to `/tmp/<project>-build` inside WSL2's native Linux ext4 filesystem before running `docker build`.

---

### B. Single-Image Build Strategy ([Containerfile](file:///f:/CYPRAON_ERP/Containerfile))
1. **Layer on `frappe/erpnext:v16.62.0`:** Never rebuild Frappe & ERPNext from scratch on 8 GB RAM machines. Start with `FROM frappe/erpnext:${ERPNEXT_VERSION}` so Python, Node, Chromium, wkhtmltopdf, `frappe`, and `erpnext` are already pre-built.
2. **Low-Memory Frontend & Asset Builds (for 8 GB RAM hosts):**
   - Set `NODE_OPTIONS="--max-old-space-size=1024"` and `--network-concurrency 1 --child-concurrency 1` during `yarn install`.
   - Build standalone SPAs (such as `apps/crm/frontend`) in their **own cached `RUN` layer**, then immediately run `rm -rf node_modules` so `node_modules` isn't exported into the final image layer.
   - For apps with heavy optional PWA/roster postinstall scripts (like `hrms`), run `yarn install --ignore-scripts --network-concurrency 1` and compile Desk JS/CSS directly with `cd apps/frappe && node esbuild --production --apps ...` (skipping `--run-build-command`).
3. **Asset Symlink Rule (Critical for App Icons & SPAs):**
   - Official `frappe_docker` images move `sites/assets` to `/home/frappe/frappe-bench/assets` and link it back at container boot via `entrypoint.sh`.
   - `node esbuild --production` outputs `dist/` folders inside `sites/assets/<app>`, **without** creating symlinks to `apps/<app>/<app>/public`. Without symlinks, app icons and SPAs (`/assets/crm/frontend/...`) return `404`.
   - **Fix in [Containerfile](file:///f:/CYPRAON_ERP/Containerfile):** Copy generated `sites/assets/<app>/dist` into `apps/<app>/<app>/public/dist`, remove `sites/assets/<app>`, and create `ln -s /home/frappe/frappe-bench/apps/$app/$app/public sites/assets/$app` for every installed app, then move `sites/assets` back to `/home/frappe/frappe-bench/assets`.
4. **Scoped `chmod` Rule:** Only run `chmod -R g=u` on newly added `apps/<new_app>` directories and `assets/assets.json` — never on the entire `frappe-bench` directory (which forces a multi-GB overlayfs copy-up).

---

### C. Compose & Database Stability Fundamentals ([compose.yaml](file:///f:/CYPRAON_ERP/compose.yaml))
1. **Top-Level `restart: unless-stopped`:** Standalone `docker compose` ignores Swarm's `deploy.restart_policy`. Always put `restart: unless-stopped` on all 9 runtime services so containers recover across Docker/WSL restarts.
2. **Avoid MariaDB Deadlock During First Site Creation:** Starting `backend`, `scheduler`, and workers simultaneously with `bench new-site` triggers `MySQLdb.OperationalError: (1213, Deadlock)` on `tabDefaultValue`.
   - **Solution:** [setup.ps1](file:///f:/CYPRAON_ERP/setup.ps1) runs `docker compose up -d create-site` and waits for `create-site` to exit `0` **before** running `docker compose up -d` for the rest of the stack.
3. **`create-site` Health Dependency:** `create-site` declares `depends_on: db: condition: service_healthy` so it never races MariaDB's first-time database initialization.

---

### D. Socket.IO (`websocket`) & Frappe Flow Fundamentals
1. **Internal Backend Routing for `websocket`:** `configurator` sets:
   - `webserver_host = backend`
   - `webserver_port = 8000`
   Without these, `socketio.js` tries calling `http://<site_name>:80` inside the container and fails authentication/permission checks.
2. **Origin/Host Match Rule:** Nginx (`frontend`) sets `Origin: http://${FRAPPE_SITE_NAME_HEADER}`. Socket.IO's `authenticate.js` rejects connections if `Host` ≠ `Origin`.
   - Always open the site at **`http://cypraon.localhost:8081`** (matching `SITE_NAME=cypraon.localhost`), not `http://localhost:8081` (browsers automatically resolve `*.localhost` to `127.0.0.1`).
   - Note: Real-time Flow live streaming works on `/desk` (where `/socket.io` is connected); the standalone `/crm` SPA does not open `/socket.io`.
3. **Frappe Flow Daemon (`flow-server`) Startup Fix:**
   - Mount the shared `flow-server` volume on `backend`, `queue-long`, and `queue-short` (`/home/frappe/frappe-bench/flow-server`, owned by `frappe:0`).
   - `frappe/erpnext` containers do not include `ps` (`procps`), so if a stale `daemon.pid` remains across container recreations, `bench flow-server` crashes with `FileNotFoundError: 'ps'`.
   - `backend` clears `daemon.pid` and `flow.sock` before running `bench flow-server setup || true` and `exec start.sh`.

---

## 4. Developer CLI & Script Layer

| File | Purpose |
| :--- | :--- |
| [bench.ps1](file:///f:/CYPRAON_ERP/bench.ps1) / [bench.cmd](file:///f:/CYPRAON_ERP/bench.cmd) | Single entry point: `.\bench start` (starts stack), `.\bench stop`, `.\bench restart`, `.\bench status`, `.\bench logs [svc]`, or forwards any Frappe command (e.g. `.\bench --site cypraon.localhost migrate`) into `cypraon-erp-backend-1`. |
| [start.ps1](file:///f:/CYPRAON_ERP/start.ps1) | Ensures WSL2 keep-alive + `docker.service`, runs `docker compose up -d`, polls `http://localhost:${HTTP_PORT}/login` until `200`, and prints Desk/CRM URLs. |
| [stop.ps1](file:///f:/CYPRAON_ERP/stop.ps1) | Runs `docker compose down` cleanly. |
| [setup.ps1](file:///f:/CYPRAON_ERP/setup.ps1) | Copies build context to `/tmp`, builds image, runs `create-site` alone first, then starts all services. |

---

## 5. Checklist to Clone This Blueprint for a New Project

1. **Copy the root template files** into your new project folder (e.g., `F:\NEW_PROJECT\`):
   - `.env`, `compose.yaml`, `Containerfile`, `setup.ps1`, `start.ps1`, `stop.ps1`, `bench.ps1`, `bench.cmd`
2. **Update project identity & ports:**
   - In `.env`: change `CUSTOM_IMAGE`, `SITE_NAME` (e.g., `myclient.localhost`), `ADMIN_PASSWORD`, `DB_ROOT_PASSWORD`, and `HTTP_PORT` (pick a unique port like `8082` if running alongside Cypraon ERP).
   - In `compose.yaml`: change top-level `name: new-project` (so Docker volumes & networks are isolated) and update the `bench new-site --install-app ...` list.
3. **Update scripts for the new folder name:**
   - In `setup.ps1`, `start.ps1`, `stop.ps1`, `bench.ps1`: update `$WslErpDir = "/mnt/f/NEW_PROJECT"` and container name `new-project-backend-1` in `bench.ps1`.
4. **Customize apps in `Containerfile` and `apps/`:**
   - Place any custom Frappe app under `apps/<my_custom_app>/` and `COPY` it in `Containerfile`, `uv pip install -e apps/<my_custom_app> --python env/bin/python`, include it in `node esbuild --production --apps ...`, and include it in the asset symlink loop.
5. **Run once to build & launch:**
   ```powershell
   cd f:\NEW_PROJECT
   .\setup.ps1
   ```
6. **Daily workflow:**
   ```powershell
   .\bench start     # Start project
   .\bench status    # Check containers & flow-server
   .\bench stop      # Stop project
   ```
