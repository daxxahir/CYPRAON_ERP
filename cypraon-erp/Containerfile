# Unified Cypraon ERP image (Phase 1 + Phase 2 combined) layered on frappe/erpnext:v16.62.0
# Includes: frappe, erpnext, payments, india_compliance, hrms, crm, frappe_whatsapp
ARG ERPNEXT_VERSION=v16.62.0
FROM frappe/erpnext:${ERPNEXT_VERSION}

USER frappe
WORKDIR /home/frappe/frappe-bench

# Copy local frappe_whatsapp app from workspace
COPY --chown=frappe:0 frappe_whatsapp /home/frappe/frappe-bench/apps/frappe_whatsapp

# 1. Install Phase 1 apps (payments, india_compliance)
RUN bench get-app --branch version-16 --skip-assets https://github.com/frappe/payments && \
    bench get-app --branch version-16 --skip-assets https://github.com/resilient-tech/india-compliance && \
    rm -rf apps/payments/.git apps/india_compliance/.git

# 2. Clone Phase 2 apps (hrms, crm) and install Python dependencies for all apps
RUN git clone --depth 1 --branch version-16 https://github.com/frappe/hrms apps/hrms && \
    git clone --depth 1 --branch version-16 https://github.com/frappe/crm apps/crm && \
    rm -rf apps/hrms/.git apps/crm/.git apps/frappe_whatsapp/.git && \
    uv pip install -e apps/frappe_whatsapp -e apps/hrms -e apps/crm --python env/bin/python

# 3. Build CRM frontend SPA and Desk assets safely (low memory)
RUN export NODE_OPTIONS="--max-old-space-size=1024" && \
    (cd apps/crm/frontend && yarn install --network-concurrency 1 --child-concurrency 1 && yarn build && rm -rf node_modules)

RUN export NODE_OPTIONS="--max-old-space-size=1024" && \
    (cd apps/hrms && yarn install --ignore-scripts --network-concurrency 1) && \
    (cd apps/crm && yarn install --ignore-scripts --network-concurrency 1) && \
    cp -r /home/frappe/frappe-bench/assets /home/frappe/frappe-bench/sites/assets && \
    (cd apps/frappe && node esbuild --production --apps payments,india_compliance,hrms,crm,frappe_whatsapp) && \
    for app in payments india_compliance hrms crm frappe_whatsapp; do \
      if [ -d "sites/assets/$app/dist" ]; then \
        rm -rf "apps/$app/$app/public/dist" && \
        cp -r "sites/assets/$app/dist" "apps/$app/$app/public/dist"; \
      fi; \
      rm -rf "sites/assets/$app" && \
      ln -s "/home/frappe/frappe-bench/apps/$app/$app/public" "sites/assets/$app"; \
    done && \
    rm -rf /home/frappe/frappe-bench/assets && \
    mv /home/frappe/frappe-bench/sites/assets /home/frappe/frappe-bench/assets && \
    rm -rf apps/hrms/node_modules apps/crm/node_modules && \
    chmod -R g=u apps/payments apps/india_compliance apps/hrms apps/crm apps/frappe_whatsapp assets/assets.json 2>/dev/null || true
