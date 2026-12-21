---
name: cissa-selfhost
description: Install and verify Cissa Home from its public release, or help the owner maintain an existing installation.
---

# Set up Cissa Home

Use the [setup guide](https://github.com/Cissa-ai/cissa-server-releases/blob/main/setup.md) for remote access, model choices, backups and troubleshooting. The owner enters credentials in their own browser or terminal.

## Check first

1. Confirm Linux or macOS, x86-64 or ARM64, at least 4 GB of RAM, Bash, curl, OpenSSL or Python 3, a running Docker daemon and Compose 2.33.1 or newer.
2. Check for an existing installation at `${CISSA_HOME_DIR:-$HOME/cissa-home}` and for an existing stack or data volume named for `${CISSA_STACK_NAME:-cissa-home}`. Preserve existing data, settings, keys and volumes. Never reinstall to fix a missing key.
3. Check port availability with `ss` or `lsof`. By default, Admin (18001) and the sign-in callback (18003) are local. The device API (18000) and web app (18443) listen on all interfaces. Keep them on a trusted network. On a remote server, forward the local ports over SSH. Keep Admin off the public internet.

```sh
docker info >/dev/null
docker compose version
```

## Install once

For a fresh installation, export any overrides first. Run the installer in a private terminal. Its output includes a one-time admin link. If your terminal transcripts are shared, hide the output and let the owner retrieve the link locally.

```bash
curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

Never paste setup links, device codes, passwords, API keys, logs or `cissa.env` into chat. Never reset the admin login or change providers without the owner’s request.

## Verify

Use the saved install directory, stack name and ports. These commands assume the defaults. Inspect only health and status, keeping the setup link private.

```sh
cd "${CISSA_HOME_DIR:-$HOME/cissa-home}"
docker compose --project-name "${CISSA_STACK_NAME:-cissa-home}" --env-file cissa.env -f compose.yaml ps
for url in https://localhost:18000/readyz https://localhost:18001/home-setup/api/status https://localhost:18443/; do
  curl --noproxy '*' -kfsS --max-time 10 --retry 5 --retry-all-errors --retry-delay 2 -o /dev/null -w '%{http_code}\n' "$url" || exit 1
done
```

Expect healthy `postgres` and `cissa` services and three HTTP 200 results. The local checks allow a self-signed certificate and send no credentials. If a check fails, report the failing service and a redacted reason. Stop before changing or removing data.

## Hand over

Ask the owner to open the printed link or run `~/cissa-home/install.sh setup-url` locally if setup is unclaimed. They create the admin login, choose transcription and language providers, review the optional decision model and connect a device. Explain which choices send audio or text off the server and which incur charges. Do not enroll them in a paid service.

Give the owner the web app address and [backup instructions](https://github.com/Cissa-ai/cissa-server-releases/blob/main/setup.md#back-up-before-updating). Confirm a backup before updating a working installation.
