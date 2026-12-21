# Cissa Home setup and maintenance

[Install Cissa Home](README.md#quickstart) on a trusted network. The installer creates `~/cissa-home` and downloads the software for your computer. You can run Home without a GPU or a Cissa Cloud account. External providers may charge for processing.

## Choose where your data goes

In the setup link, create your admin login, then choose each service independently. Select **Set up later** to skip a step. You can change the selections in **Cissa Admin → Models and prompts → Providers**.

| Step | What it processes | Choices |
| --- | --- | --- |
| Transcription | Audio from your recordings | A configured local worker, your own speech provider, or **Cissa Cloud or another Cissa server** |
| Language model | Text for summaries and Ask | An installed model, an **OpenAI-compatible endpoint**, another provider, or **Cissa credits** |
| Decision model | Questions about what to act on and their context | Your own decision provider or **Cissa credits** |

### OpenAI-compatible endpoint

Select **OpenAI-compatible endpoint** under **Other language model providers**. Enter the base URL as seen from the server, including `/v1`, and the provider’s API key. Load the model list or enter the exact model ID. Inside Docker, `localhost` refers to the container. Use a reachable address for a model running on another machine.

The December 21 release uses **Chat Completions** (`/v1/chat/completions`). An endpoint that only accepts **Responses** (`/v1/responses`) needs a version with the API selector. Keep the operation name out of the base URL.

### Cissa credits

For transcription, select **Cissa Cloud or another Cissa server**. For language or decision models, select **Cissa credits**. Use the HTTPS address and API key from your Cissa account. Only an account with access to the selected service can use it. Choosing Home does not activate paid services.

Home sends audio to the selected transcription server. For credit-funded language and decision models, Home sends the relevant text directly to DeepInfra. Review the model’s credit rate before saving. If the service is unavailable, choose your own provider or **Set up later**.

## Connect a device

Select **Finish setup**. Scan the single-use QR code with Cissa Connected, or select **Copy code** and paste it into the web app or [Cissa Desktop](https://github.com/Cissa-ai/cissa-desktop-releases). Select **New code** if it expires. To pair later, open **Accounts** in Cissa Admin and choose **Onboard a device**.

The browser may warn about a locally issued certificate. Verify the host and certificate before trusting it. On another device, use the server’s reachable address in place of `localhost`.

## Remote access

Keep Admin private. For a remote machine, run this on your own computer, replacing `user@your-host` with your SSH destination. Keep the connection open while setting up Home.

```sh
ssh -N -L 18001:127.0.0.1:18001 -L 18003:127.0.0.1:18003 user@your-host
```

Open the printed one-time link on your computer. The second port carries the optional ChatGPT sign-in callback.

| Default port | Purpose | Listens on |
| --- | --- | --- |
| 18001 | [Setup and Admin](https://localhost:18001/#/admin) | This computer only |
| 18003 | Sign-in callback | This computer only |
| 18443 | [Web app](https://localhost:18443) | All interfaces |
| 18000 | Device API | All interfaces |

Limit the web and device ports to your trusted network or VPN. To change defaults, **export** the settings before the first install so the installer receives them. For example, to keep all access local and move the web port, run these lines before the [install command](README.md#quickstart).

```sh
export CISSA_HTTP_BIND=127.0.0.1 CISSA_WEB_BIND=127.0.0.1
export CISSA_WEB_PORT=19443
```

The other port settings are `CISSA_HTTP_PORT`, `CISSA_ADMIN_HTTP_PORT` and `CISSA_HOME_CALLBACK_PORT`. Set `CISSA_HOME_DIR` to change the install directory. Use a distinct `CISSA_STACK_NAME` and unused ports for a second installation. The installer preserves the existing `cissa.env` on reruns.

## Back up before updating

Keep a secure offline copy of `~/cissa-home/keys/envelope.key`. Losing it makes encrypted recordings and records unreadable. A key alone cannot restore a server.

Stop Home before making a cold backup. Securely copy the entire installation directory, including hidden files, `cissa.env`, keys, certificates, `objects/` and `state/`, together with the matching Docker volume `cissa-home_postgres-data`. A custom stack name changes the volume prefix. Start Home again and test restores separately, keeping the original data intact.

## Manage Home

Use the installed script. Change the path if you chose a different folder. Run one command at a time.

```sh
~/cissa-home/install.sh status           # Health and addresses
~/cissa-home/install.sh setup-url        # One-time link, until claimed
~/cissa-home/install.sh set-admin-login  # Reset the admin login locally
~/cissa-home/install.sh logs             # Follow logs, Ctrl+C to exit
~/cissa-home/install.sh stop             # Stop and preserve data
~/cissa-home/install.sh start            # Start again
~/cissa-home/install.sh update           # Pull and restart after a backup
```

The setup link grants access until claimed. Keep terminal output and logs private. If startup is slow, check **status** and **logs** before retrying. The server and database should both become healthy. The database certificate helper exits after completing its work.

## Images and versions

Docker selects an x86-64 or ARM64 image. The [latest release](https://github.com/Cissa-ai/cissa-server-releases/releases/latest) lists the exact versioned tags and digests. All tags below use [axailotl/cissa-selfhost](https://hub.docker.com/r/axailotl/cissa-selfhost/tags).

| Tags | Purpose |
| --- | --- |
| `server-latest` | Home API, worker, audio processing, web app and Admin |
| `postgres-latest` | PostgreSQL with pgvector and encrypted database connections |
| `parakeet-ada`, `parakeet-blackwell` | Optional NVIDIA transcription workers for Parakeet |
| `qwen-ada`, `qwen-blackwell` | Optional NVIDIA transcription workers for Qwen3-ASR |

The standard installer starts Home and PostgreSQL. Optional workers need separate GPU configuration.
