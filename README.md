<img align="right" width="260" src="images/green-magpie-server.webp" alt="A green magpie perched on a home server">

# Cissa Home

Turn conversations into a searchable Journal on your own server. You choose where audio and text are processed.

## What you need

- Linux or macOS on x86-64 or ARM64, with at least 4 GB of RAM.
- Docker running with Compose 2.33.1 or newer, Bash, curl, and either OpenSSL or Python 3.

<a id="quickstart-60-seconds"></a>

## Quickstart

Run this in a terminal on your server.

```bash
curl -fsSL https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/install.sh | bash
```

1. Open the one-time setup link printed in the terminal. Create your admin login.
2. Choose a **transcription provider** for audio and a **language model** for summaries and Ask. Use your own providers, an OpenAI-compatible endpoint for text, or **Cissa credits** where available. The decision model can wait.
3. Review your choices and select **Finish setup**. Scan the code with [Cissa Connected](https://github.com/Cissa-ai/cissa-mobile-releases) or paste it into the web app at the address printed in the terminal.

[Setup guide, remote access and backups](setup.md)

## Set up with an AI agent

> Read https://raw.githubusercontent.com/Cissa-ai/cissa-server-releases/main/SKILL.md and install Cissa Home here. Verify it starts and let me enter my credentials locally.

[Agent instructions](AGENTS.md) · [Installable skill](skills/cissa-selfhost/SKILL.md)

## License

Cissa software uses the [Apache License 2.0](LICENSE). Third-party software and models keep their own licenses.
