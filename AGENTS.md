# Cissa Home — AI Agent Setup Guide

Use this guide when a user asks you to install, verify, configure, upgrade, or troubleshoot self-hosted **Cissa Home** on their machine.

## Safety Rules

1. **Never print or commit secrets:** Do not echo `CISSA_POSTGRES_PASSWORD`, `keys/envelope.key`, provider API keys, or `cissa.env` contents.
2. **Never delete or replace `keys/envelope.key` or the `*_postgres-data` Docker volume** on an install that already has data.
3. **Never expose Admin (`18001`) publicly** unless the user explicitly asks and puts TLS/auth/tailnet protection in front of it. Default bind is `127.0.0.1:18001`.

## 1. Preflight Checks

Verify Docker and Compose v2 are working and ports are free:

```bash
docker --version
docker compose version
docker info >/dev/null
```

Check whether default ports (`18000`, `18001`, `18443`, `18003`) are already in use:

```bash
ss -tlnp 2>/dev/null | grep -E ':(18000|18001|18443|18003)\b' || true
```

If any port conflicts, set `CISSA_HTTP_PORT`, `CISSA_ADMIN_HTTP_PORT`, `CISSA_WEB_PORT`, and `CISSA_HOME_CALLBACK_PORT` before running `install.sh`.

## 2. Install & Start Cissa Home

```bash
curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

Optional environment overrides:
- `CISSA_HOME_DIR` (default: `$HOME/cissa-home`)
- `CISSA_STACK_NAME` (default: `cissa-home`)
- `CISSA_HTTP_PORT` (default: `18000`)
- `CISSA_ADMIN_HTTP_PORT` (default: `18001`)
- `CISSA_WEB_PORT` (default: `18443`)
- `CISSA_HOME_CALLBACK_PORT` (default: `18003`)

## 3. Verify End-to-End Health

Run these checks before handing the URLs to the user (substitute custom ports if overridden):

```bash
# 1. Container health
docker compose --project-name "${CISSA_STACK_NAME:-cissa-home}" \
  --env-file "${CISSA_HOME_DIR:-$HOME/cissa-home}/cissa.env" \
  -f "${CISSA_HOME_DIR:-$HOME/cissa-home}/compose.yaml" ps

# 2. Device API readiness
curl -kfsS https://localhost:${CISSA_HTTP_PORT:-18000}/readyz

# 3. Admin Home Setup API
curl -kfsS https://localhost:${CISSA_ADMIN_HTTP_PORT:-18001}/home-setup/api/status

# 4. Customer Web App (PWA)
curl -kfsS -o /dev/null -w '%{http_code}\n' https://localhost:${CISSA_WEB_PORT:-18443}/
```

Expected:
- `postgres` and `cissa` containers both show `(healthy)`.
- `/readyz` returns `200`.
- `/home-setup/api/status` returns JSON (`bootstrap_required: true` on a fresh install).
- Customer Web App returns `200`.

## 4. Hand Off to the User

Give the user:
1. The **one-time Admin Setup link** (`~/cissa-home/install.sh setup-url`), or if they asked you to pre-create an admin account via CLI, run:
   ```bash
   CISSA_ADMIN_EMAIL="user@example.com" CISSA_ADMIN_PASSWORD="<generated>" \
     ~/cissa-home/install.sh set-admin-login
   ```
   and hand them `https://localhost:18001/#/admin` plus the credentials.
2. The **Customer Web App** URL (`https://localhost:18443`).
3. If installing on a remote host over SSH, provide the exact SSH tunnel command:
   ```bash
   ssh -L 18001:127.0.0.1:18001 -L 18003:127.0.0.1:18003 <user>@<host>
   ```
4. A reminder to back up `~/cissa-home/keys/envelope.key` offline.

## 5. Common Troubleshooting

- **Browser TLS warning:** Cissa Home generates a local self-signed TLS 1.3 certificate on first boot. This is expected on localhost/LAN; proceed past the browser warning.
- **Container unhealthy / startup failure:** Inspect logs with `~/cissa-home/install.sh logs` (do not paste any secret values into chat).
- **Reset forgotten admin password:** Run `~/cissa-home/install.sh set-admin-login`.
- **Upgrade to latest release:** Run `~/cissa-home/install.sh update`.
- **GPU ASR images:** Pre-built NVIDIA CUDA ASR workers (`parakeet-ada`, `parakeet-blackwell`, `qwen-ada`, `qwen-blackwell`) are published alongside `server-latest` and `postgres-latest` at `docker.io/axailotl/cissa-selfhost`.
