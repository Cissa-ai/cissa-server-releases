# Cissa Home — Self-Hosted Server Releases

Run your own private **Cissa Home** server in two containers (Cissa server + hardened PostgreSQL 18 with pgvector and post-quantum ML-DSA-65 database TLS). No source build or private repo access required — the Web App (PWA), Admin UI, API, background worker, and audio kernel are bundled directly in the public container images.

## Quickstart (60 seconds)

Requirements: **Docker** with **Docker Compose v2** (`docker compose`) and **4 GB+ RAM** (Linux or macOS).

```bash
curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

The installer:
1. Creates `~/cissa-home` (override with `CISSA_HOME_DIR=/your/path`) with private encryption keys and a generated `cissa.env`.
2. Pulls `docker.io/axailotl/cissa-selfhost:server-latest` and `docker.io/axailotl/cissa-selfhost:postgres-latest`.
3. Generates an install-local ML-DSA-65 TLS CA for PostgreSQL and starts the stack.
4. Prints a **one-time Admin Setup link**:
   ```text
   https://localhost:18001/#/home-setup?bootstrap=<one-time-token>
   ```

## First-Time Setup

1. **Open the printed setup link** in your browser and accept the local self-signed HTTPS certificate.
2. **Create your Admin login** (email + password).
3. **Configure your providers** on the setup screen (and later anytime under **Admin → Providers**):
   - **Transcription:** ElevenLabs, Deepgram, AssemblyAI, Soniox, or a local GPU ASR worker.
   - **Language model:** OpenRouter (auto-loads available models from your API key), Sign in with ChatGPT, OpenAI, Anthropic, or an OpenAI-compatible/Ollama endpoint.
   - Use **Test connection** to verify credentials before saving.
4. **Connect your Web browser or phone:**
   - In **Admin → Devices**, generate a pairing code or QR code.
   - Open the **Customer Web App** at `https://localhost:18443` (or the Cissa mobile app), paste the device setup code (or scan the QR code), and start recording.

## Ports

| Port | Bind (default) | Purpose |
| --- | --- | --- |
| `18001` | `127.0.0.1` | Admin & Setup UI (`https://localhost:18001/#/admin`) — loopback-only by default |
| `18443` | `0.0.0.0` | Customer Web App PWA (`https://localhost:18443`) |
| `18000` | `0.0.0.0` | Phone & Device HTTPS API (`TLS 1.3` with hybrid post-quantum key exchange) |
| `18003` | `127.0.0.1` | Loopback OAuth callback for ChatGPT sign-in |

Customize ports before installing:

```bash
CISSA_HTTP_PORT=18000 \
CISSA_WEB_PORT=18443 \
CISSA_ADMIN_HTTP_PORT=18001 \
CISSA_HOME_DIR="$HOME/cissa-home" \
  curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

> **Remote server note:** Port `18001` (Admin UI) is bound to `127.0.0.1` on purpose. When installing on a remote VPS, forward it securely over SSH (`ssh -L 18001:127.0.0.1:18001 -L 18003:127.0.0.1:18003 user@your-host`) instead of exposing admin directly on the public internet.

## Public Docker Images

Docker selects the matching Cissa Home server and PostgreSQL images for x86-64 or ARM64. See the [latest release](https://github.com/Cissa-ai/cissa-server-releases/releases/latest) for versioned tags and image digests, or browse [all tags on Docker Hub](https://hub.docker.com/r/axailotl/cissa-selfhost/tags).

| Image | Role | Hardware |
| --- | --- | --- |
| `docker.io/axailotl/cissa-selfhost:server-latest` | Cissa Home all-in-one server (API, worker, audio kernel, Admin UI, Customer Web PWA, TLS 1.3 edge proxy) | CPU (`linux/amd64`, `linux/arm64`) |
| `docker.io/axailotl/cissa-selfhost:postgres-latest` | Hardened PostgreSQL 18 + `pgvector` with ML-DSA-65 TLS entrypoint | CPU (`linux/amd64`, `linux/arm64`) |
| `docker.io/axailotl/cissa-selfhost:parakeet-ada` | Optional Parakeet TDT GPU ASR worker (NVIDIA CUDA) | NVIDIA Ada / Ampere / Hopper GPU |
| `docker.io/axailotl/cissa-selfhost:parakeet-blackwell` | Optional Parakeet TDT GPU ASR worker (NVIDIA CUDA) | NVIDIA Blackwell GPU |
| `docker.io/axailotl/cissa-selfhost:qwen-ada` | Optional Qwen3-ASR GPU worker (NVIDIA CUDA + vLLM) | NVIDIA Ada / Ampere / Hopper GPU |
| `docker.io/axailotl/cissa-selfhost:qwen-blackwell` | Optional Qwen3-ASR GPU worker (NVIDIA CUDA + vLLM) | NVIDIA Blackwell GPU |

Core Cissa Home only needs `server-latest` + `postgres-latest` (no GPU required when using cloud transcription such as ElevenLabs/Deepgram/AssemblyAI/Soniox).

## Let Your AI Agent Set It Up

Want Claude Code, Codex, Antigravity, or Cursor to install and verify Cissa Home for you?

- **Agent instructions:** [`AGENTS.md`](./AGENTS.md)
- **Installable Agent Skill:** [`SKILL.md`](./SKILL.md) (also at [`skills/cissa-selfhost/SKILL.md`](./skills/cissa-selfhost/SKILL.md))

Example prompt for your AI coding assistant:
> Read `https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/SKILL.md` and install Cissa Home on this machine for me.

## Day-2 Management

Once installed into `~/cissa-home`, manage your server with `~/cissa-home/install.sh`:

```bash
~/cissa-home/install.sh status           # Check health and print URLs
~/cissa-home/install.sh setup-url        # Reprint the one-time setup link (if unused)
~/cissa-home/install.sh set-admin-login  # Set or reset admin email & password via CLI
~/cissa-home/install.sh update           # Pull latest server/postgres images and restart
~/cissa-home/install.sh logs             # Tail live server logs
~/cissa-home/install.sh stop             # Stop containers (preserves all data)
~/cissa-home/install.sh start            # Start containers again
```

## Backups & Data Safety

Your install stores all durable state in:
- `~/cissa-home/keys/envelope.key` — **Back this file up offline immediately.** Without it, encrypted audio and sealed database columns cannot be decrypted.
- `~/cissa-home/objects/` — Encrypted audio objects.
- `~/cissa-home/state/` — Stack metadata, TLS trust policy, and tunables.
- Docker volume `cissa-home_postgres-data` — PostgreSQL database.

## Software license

Cissa licenses its software under the [Apache License 2.0](LICENSE), including
the Cissa Home installer, Compose configuration, server and workers. Third-party
software and models retain their own licenses.
