---
name: cissa-selfhost
description: Install, verify, configure, upgrade, or troubleshoot a self-hosted Cissa Home server using the public Docker images at docker.io/axailotl/cissa-selfhost. Use when the user asks to set up Cissa Home, deploy self-hosted Cissa, create or reset a Cissa admin login, or debug a local Cissa Home Docker stack.
---

# Cissa Home Self-Hosted Setup Skill

Follow this procedure to deploy or manage a self-hosted **Cissa Home** server from the public release images (`docker.io/axailotl/cissa-selfhost`).

## Core Images

- `docker.io/axailotl/cissa-selfhost:server-latest` — Cissa Home server (API, worker, audio kernel, Admin UI, Customer Web PWA, TLS 1.3 edge proxy).
- `docker.io/axailotl/cissa-selfhost:postgres-latest` — Hardened PostgreSQL 18 + `pgvector` with ML-DSA-65 TLS entrypoint.
- Optional NVIDIA GPU ASR workers: `parakeet-ada`, `parakeet-blackwell`, `qwen-ada`, `qwen-blackwell`.

## Hard Safety Rules

- **Never** print `cissa.env`, `CISSA_POSTGRES_PASSWORD`, `keys/envelope.key`, or API keys to stdout/chat.
- **Never** delete or regenerate `keys/envelope.key` or `*_postgres-data` when existing data is present.
- Keep Admin UI (`18001`) bound to `127.0.0.1` by default; on remote servers instruct the user to tunnel `18001` and `18003` over SSH.

## Procedure

### 1. Check Host Prerequisites

Verify Docker, Docker Compose v2, free disk/RAM (4 GB+ recommended), and free ports (`18000`, `18001`, `18443`, `18003`):

```bash
docker --version && docker compose version && docker info >/dev/null
ss -tlnp 2>/dev/null | grep -E ':(18000|18001|18443|18003)\b' || true
```

If any default port is occupied, pick free ports and pass them via `CISSA_HTTP_PORT`, `CISSA_ADMIN_HTTP_PORT`, `CISSA_WEB_PORT`, `CISSA_HOME_CALLBACK_PORT`.

### 2. Run the Standalone Installer

```bash
curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

To customize the directory or stack name, export `CISSA_HOME_DIR` (default `$HOME/cissa-home`) and/or `CISSA_STACK_NAME` (default `cissa-home`) before invoking `bash`.

### 3. Verify All Endpoints Before Replying

```bash
curl -kfsS "https://localhost:${CISSA_HTTP_PORT:-18000}/readyz"
curl -kfsS "https://localhost:${CISSA_ADMIN_HTTP_PORT:-18001}/home-setup/api/status"
curl -kfsS -o /dev/null -w '%{http_code}\n' "https://localhost:${CISSA_WEB_PORT:-18443}/"
```

All three must return HTTP `200`, and both `postgres` and `cissa` must show `healthy` in `~/cissa-home/install.sh status`.

### 4. Complete First-Run Hand-Off

- **Browser setup (recommended):** Give the user the one-time setup URL printed by `~/cissa-home/install.sh setup-url`. In the browser they will create their Admin email/password, choose Transcription & Language providers (e.g. ElevenLabs + OpenRouter or ChatGPT), and pair their Web/Mobile device.
- **Headless / CLI admin creation (if the user asks for an immediate login):**
  ```bash
  CISSA_ADMIN_EMAIL="<email>" CISSA_ADMIN_PASSWORD="<strong-password>" \
    ~/cissa-home/install.sh set-admin-login
  ```
  Then direct them to `https://localhost:${CISSA_ADMIN_HTTP_PORT:-18001}/#/admin`.
- Always provide the Customer Web App URL (`https://localhost:${CISSA_WEB_PORT:-18443}`) and remind them to back up `~/cissa-home/keys/envelope.key` offline.

### 5. Day-2 Operations

- **Upgrade:** `~/cissa-home/install.sh update`
- **Status:** `~/cissa-home/install.sh status`
- **Logs:** `~/cissa-home/install.sh logs`
- **Reset admin password:** `~/cissa-home/install.sh set-admin-login`
- **Stop / Start:** `~/cissa-home/install.sh stop` / `~/cissa-home/install.sh start`
