#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Standalone installer and lifecycle helper for self-hosted Cissa Home.
# Pulls pre-built public images from docker.io/axailotl/cissa-selfhost.
#
# Quickstart:
#   curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
#
# Subcommands (run from the install directory or with CISSA_HOME_DIR=/path):
#   install (default)  Prepare config, pull images, start stack, print setup link
#   setup-url          Print the one-time browser Admin Setup URL (if unused)
#   set-admin-login    Set or reset the Admin email and password from this terminal
#   status             Show container health and URLs
#   update             Pull latest public images and restart
#   logs               Tail Cissa server logs
#   start / stop       Start or stop the stack

set -euo pipefail

RAW_BASE="${CISSA_RELEASES_RAW_BASE:-https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main}"
SERVER_IMAGE_DEFAULT="docker.io/axailotl/cissa-selfhost:server-latest"
POSTGRES_IMAGE_DEFAULT="docker.io/axailotl/cissa-selfhost:postgres-latest"

die() {
  echo "error: $*" >&2
  exit 1
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required command '$1' is not installed."
}

random_token() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 32 | tr '+/' '-_' | tr -d '=\n'
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import secrets; print(secrets.token_urlsafe(32), end="")'
  else
    die "Need either openssl or python3 to generate cryptographic secrets."
  fi
}

random_envelope_key() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 32
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import base64, os; print(base64.b64encode(os.urandom(32)).decode())'
  else
    die "Need either openssl or python3 to generate envelope.key."
  fi
}

SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ -n "${CISSA_HOME_DIR:-}" ]]; then
  INSTALL_DIR="$CISSA_HOME_DIR"
elif [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/cissa.env" ]]; then
  INSTALL_DIR="$SCRIPT_DIR"
else
  INSTALL_DIR="${HOME}/cissa-home"
fi

ENV_FILE="$INSTALL_DIR/cissa.env"
COMPOSE_FILE="$INSTALL_DIR/compose.yaml"

setting() {
  local key="$1"
  [[ -f "$ENV_FILE" ]] || return 0
  sed -n "s/^${key}=//p" "$ENV_FILE" | tail -n 1
}

dc() {
  local project
  project="$(setting CISSA_STACK_NAME)"
  project="${project:-${CISSA_STACK_NAME:-cissa-home}}"
  docker compose --project-name "$project" --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"
}

check_docker() {
  need_cmd docker
  docker compose version >/dev/null 2>&1 || die "Docker Compose v2 ('docker compose') is required."
  docker info >/dev/null 2>&1 || die "Docker daemon is not reachable. Start Docker and check your user permissions."
}

fetch_file() {
  local rel="$1" dest="$2"
  if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/$rel" ]]; then
    if [[ "$(cd "$(dirname "$dest")" && pwd)/$(basename "$dest")" != "$SCRIPT_DIR/$rel" ]]; then
      cp "$SCRIPT_DIR/$rel" "$dest"
    fi
    return 0
  fi
  need_cmd curl
  curl -fsSL "$RAW_BASE/$rel" -o "$dest"
}

dir_has_entries() {
  local d="$1"
  [[ -d "$d" ]] && [[ -n "$(ls -A "$d" 2>/dev/null || true)" ]]
}

ensure_runtime_identity() {
  local uid gid
  uid="$(setting CISSA_RUNTIME_UID)"
  gid="$(setting CISSA_RUNTIME_GID)"
  if [[ -z "$uid" ]]; then
    uid="${CISSA_RUNTIME_UID:-$(id -u)}"
    [[ "$uid" != "0" ]] || uid="10001"
  fi
  if [[ -z "$gid" ]]; then
    gid="${CISSA_RUNTIME_GID:-$(id -g)}"
    [[ "$gid" != "0" ]] || gid="10001"
  fi
  RUNTIME_UID="$uid"
  RUNTIME_GID="$gid"
}

prepare_install() {
  mkdir -p "$INSTALL_DIR"
  INSTALL_DIR="$(cd "$INSTALL_DIR" && pwd)"
  ENV_FILE="$INSTALL_DIR/cissa.env"
  COMPOSE_FILE="$INSTALL_DIR/compose.yaml"

  ensure_runtime_identity

  fetch_file "compose.yaml" "$COMPOSE_FILE"
  if [[ ! -f "$INSTALL_DIR/install.sh" ]]; then
    fetch_file "install.sh" "$INSTALL_DIR/install.sh"
    chmod +x "$INSTALL_DIR/install.sh"
  fi

  local dir
  for dir in \
    "$INSTALL_DIR/state" \
    "$INSTALL_DIR/state/database-tls" \
    "$INSTALL_DIR/state/home-setup" \
    "$INSTALL_DIR/objects" \
    "$INSTALL_DIR/keys" \
    "$INSTALL_DIR/tls" \
    "$INSTALL_DIR/edge-proxy" \
    "$INSTALL_DIR/executor-batch" \
    "$INSTALL_DIR/database-tls" \
    "$INSTALL_DIR/database-tls/ca" \
    "$INSTALL_DIR/database-tls/server"; do
    mkdir -p -m 0700 "$dir"
    if (( EUID == 0 )); then
      chown "$RUNTIME_UID:$RUNTIME_GID" "$dir"
    fi
  done

  # Envelope wrapping key: create once on an empty install, never overwrite if data exists.
  local key_file="$INSTALL_DIR/keys/envelope.key"
  if [[ ! -f "$key_file" ]]; then
    if dir_has_entries "$INSTALL_DIR/objects" || [[ -f "$INSTALL_DIR/state/stack.json" ]]; then
      die "$key_file is missing, but this install already has stored data. Restore envelope.key (mode 0400) from backup before starting."
    fi
    (
      umask 0377
      random_envelope_key >"$key_file"
    )
    chmod 0400 "$key_file"
    if (( EUID == 0 )); then
      chown "$RUNTIME_UID:$RUNTIME_GID" "$key_file"
    fi
    echo "Created envelope encryption key: $key_file (back this file up offline!)"
  fi

  # Default tunables file so speech starts clean until you choose a provider in Home Setup.
  local tunables_file="$INSTALL_DIR/state/tunables.toml"
  if [[ ! -f "$tunables_file" ]]; then
    printf '[speech]\nbatch_engines = []\nlive_engine = ""\n' >"$tunables_file"
    if (( EUID == 0 )); then
      chown "$RUNTIME_UID:$RUNTIME_GID" "$tunables_file"
    fi
  fi

  # One-time browser bootstrap token for initial Admin Setup (created only before first setup).
  local token_file="$INSTALL_DIR/state/home-setup/bootstrap-token"
  if [[ ! -f "$INSTALL_DIR/state/stack.json" && ! -f "$token_file" ]]; then
    (
      umask 0177
      printf '%s\n' "$(random_token)" >"$token_file"
    )
    if (( EUID == 0 )); then
      chown "$RUNTIME_UID:$RUNTIME_GID" "$token_file"
    fi
  fi

  # Create cissa.env once; preserve existing configuration on re-runs.
  if [[ ! -f "$ENV_FILE" ]]; then
    local stack_name http_port web_port admin_port callback_port
    local http_bind web_bind admin_bind ops_origin pub_origin pg_pass
    stack_name="${CISSA_STACK_NAME:-cissa-home}"
    http_port="${CISSA_HTTP_PORT:-18000}"
    web_port="${CISSA_WEB_PORT:-18443}"
    admin_port="${CISSA_ADMIN_HTTP_PORT:-18001}"
    callback_port="${CISSA_HOME_CALLBACK_PORT:-18003}"
    http_bind="${CISSA_HTTP_BIND:-0.0.0.0}"
    web_bind="${CISSA_WEB_BIND:-0.0.0.0}"
    admin_bind="${CISSA_ADMIN_BIND:-127.0.0.1}"
    ops_origin="${CISSA_OPERATIONS_ORIGIN:-https://localhost:${admin_port}}"
    pub_origin="${CISSA_PUBLIC_ORIGIN:-https://localhost:${web_port}}"
    pg_pass="${CISSA_POSTGRES_PASSWORD:-$(random_token)}"

    (
      umask 0177
      cat >"$ENV_FILE" <<EOF
# Generated by Cissa Home installer. Keep this file private (mode 0600).
CISSA_STACK_NAME=${stack_name}
CISSA_SERVER_IMAGE=${CISSA_SERVER_IMAGE:-$SERVER_IMAGE_DEFAULT}
CISSA_POSTGRES_IMAGE=${CISSA_POSTGRES_IMAGE:-$POSTGRES_IMAGE_DEFAULT}
CISSA_RUNTIME_UID=${RUNTIME_UID}
CISSA_RUNTIME_GID=${RUNTIME_GID}

CISSA_POSTGRES_PASSWORD=${pg_pass}
CISSA_DATABASE_TRANSPORT_POLICY=required
CISSA_DATABASE_TRANSPORT_POLICY_FILE=/var/lib/cissa/state/database-tls/policy.json

CISSA_STATE_DIR=${INSTALL_DIR}/state
CISSA_OBJECT_STORE_DIR=${INSTALL_DIR}/objects
CISSA_ENCRYPTION_KEY_DIR=${INSTALL_DIR}/keys
CISSA_TLS_DIR=${INSTALL_DIR}/tls
CISSA_EDGE_PROXY_HOST_DIR=${INSTALL_DIR}/edge-proxy
CISSA_EXECUTOR_BATCH_HOST_DIR=${INSTALL_DIR}/executor-batch
CISSA_DATABASE_TLS_DIR=${INSTALL_DIR}/database-tls
CISSA_TUNABLES_FILE=/var/lib/cissa/state/tunables.toml

CISSA_HTTP_TLS=on
CISSA_HOME_WEB=on
CISSA_HOME_ADMIN=on
CISSA_HTTP_BIND=${http_bind}
CISSA_HTTP_PORT=${http_port}
CISSA_WEB_BIND=${web_bind}
CISSA_WEB_PORT=${web_port}
CISSA_ADMIN_BIND=${admin_bind}
CISSA_ADMIN_HTTP_PORT=${admin_port}
CISSA_HOME_CALLBACK_PORT=${callback_port}
CISSA_OPERATIONS_ORIGIN=${ops_origin}
CISSA_PUBLIC_ORIGIN=${pub_origin}
EOF
    )
    echo "Wrote configuration: $ENV_FILE"
  fi
}

wait_for_healthy() {
  local cid status i
  echo "Waiting for Cissa Home to become healthy..."
  for i in $(seq 1 90); do
    cid="$(dc ps -q cissa 2>/dev/null || true)"
    if [[ -n "$cid" ]]; then
      status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$cid" 2>/dev/null || echo "starting")"
      if [[ "$status" == "healthy" ]]; then
        echo "Cissa Home is healthy."
        return 0
      fi
      if [[ "$status" == "exited" || "$status" == "dead" ]]; then
        echo "Cissa container stopped unexpectedly. Recent logs:" >&2
        dc logs --tail=40 cissa >&2 || true
        return 1
      fi
    fi
    sleep 2
  done
  echo "Timed out waiting for Cissa Home health check. Check logs with: $INSTALL_DIR/install.sh logs" >&2
  return 1
}

print_summary() {
  local ops_origin pub_origin http_port token_file
  ops_origin="$(setting CISSA_OPERATIONS_ORIGIN)"
  pub_origin="$(setting CISSA_PUBLIC_ORIGIN)"
  http_port="$(setting CISSA_HTTP_PORT)"
  token_file="$INSTALL_DIR/state/home-setup/bootstrap-token"

  echo
  echo "============================================================"
  echo "  Cissa Home is running"
  echo "============================================================"
  echo "  Install directory : $INSTALL_DIR"
  echo "  Admin UI          : ${ops_origin}/#/admin"
  echo "  Customer Web App  : ${pub_origin}"
  echo "  Device HTTPS API  : https://<this-host>:${http_port}"
  echo
  if [[ -s "$token_file" ]]; then
    echo "  FIRST-TIME SETUP LINK (one-time use — create your admin login & pick models):"
    echo "  ${ops_origin}/#/home-setup?bootstrap=$(tr -d '\r\n' < "$token_file")"
    echo
    echo "  Note: Your browser will ask to trust the local self-signed HTTPS certificate."
  else
    echo "  Admin setup has already been completed. Sign in at: ${ops_origin}/#/admin"
    echo "  To reset the admin login from this terminal: $INSTALL_DIR/install.sh set-admin-login"
  fi
  echo
  echo "  IMPORTANT: Back up $INSTALL_DIR/keys/envelope.key offline."
  echo "             Without it, stored audio and encrypted records cannot be decrypted."
  echo "============================================================"
}

cmd_install() {
  check_docker
  prepare_install
  if [[ "${CISSA_SKIP_PULL:-0}" != "1" ]]; then
    echo "Pulling Cissa Home public images..."
    dc pull
  fi
  echo "Starting Cissa Home..."
  dc up -d --remove-orphans
  wait_for_healthy
  print_summary
}

cmd_setup_url() {
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR. Run install.sh first."
  local token_file="$INSTALL_DIR/state/home-setup/bootstrap-token"
  [[ -s "$token_file" ]] || die "The one-time setup link was already used. Sign in at $(setting CISSA_OPERATIONS_ORIGIN)/#/admin or run: $INSTALL_DIR/install.sh set-admin-login"
  printf '%s/#/home-setup?bootstrap=%s\n' "$(setting CISSA_OPERATIONS_ORIGIN)" "$(tr -d '\r\n' < "$token_file")"
}

cmd_set_admin_login() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  local meta="$INSTALL_DIR/state/stack.json"
  [[ -f "$meta" ]] || die "Cissa Home has not initialized stack.json yet. Start the stack first."
  local email password confirm operator
  if [[ -n "${CISSA_ADMIN_EMAIL:-}" && -n "${CISSA_ADMIN_PASSWORD:-}" ]]; then
    email="$CISSA_ADMIN_EMAIL"
    password="$CISSA_ADMIN_PASSWORD"
  else
    [[ -t 0 ]] || die "Run interactively or pass CISSA_ADMIN_EMAIL and CISSA_ADMIN_PASSWORD."
    read -r -p "Admin sign-in email: " email
    read -rs -p "Admin password: " password
    echo
    read -rs -p "Confirm password: " confirm
    echo
    [[ -n "$password" && "$password" == "$confirm" ]] || die "Passwords must match."
  fi
  operator="$(dc exec -T cissa python -c 'import json; print(json.load(open("/var/lib/cissa/state/stack.json"))["operator_id"])')"
  printf '%s\n' "$password" | dc exec -T cissa cissa-server operator bind-email \
    --operator "$operator" --email "$email" --password-file /dev/stdin >/dev/null
  rm -f "$INSTALL_DIR/state/home-setup/bootstrap-token"
  echo "Admin login updated. Sign in as $email at $(setting CISSA_OPERATIONS_ORIGIN)/#/admin"
}

cmd_status() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  dc ps
  print_summary
}

cmd_update() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  fetch_file "compose.yaml" "$COMPOSE_FILE"
  dc pull
  dc up -d --remove-orphans
  wait_for_healthy
  echo "Cissa Home updated."
}

cmd_logs() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  dc logs -f --tail=100 cissa
}

cmd_start() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  dc up -d --remove-orphans
  wait_for_healthy
}

cmd_stop() {
  check_docker
  [[ -f "$ENV_FILE" ]] || die "No install found at $INSTALL_DIR."
  dc down
}

case "${1:-install}" in
  install) cmd_install ;;
  setup-url) cmd_setup_url ;;
  set-admin-login) cmd_set_admin_login ;;
  status) cmd_status ;;
  update) cmd_update ;;
  logs) cmd_logs ;;
  start) cmd_start ;;
  stop) cmd_stop ;;
  -h|--help|help)
    sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
    ;;
  *)
    die "Unknown command '$1'. Run '$0 help' for usage."
    ;;
esac
