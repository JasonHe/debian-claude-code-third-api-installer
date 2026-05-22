# Debian Claude Code Third-Party API Installer

A one-click Debian and WSL installer for [Claude Code](https://claude.ai/code) that also configures an Anthropic-compatible third-party API gateway.

The script installs Claude Code, writes gateway settings to `~/.claude/settings.json`, and defaults the Claude Code model to:

```text
qwen/qwen3-coder-480b-a35b-instruct
```

中文说明见 [README.zh-CN.md](README.zh-CN.md).

## What It Does

- Installs Debian dependencies with `apt`.
- Runs the official Claude Code native Linux installer.
- Ensures `~/.local/bin` is added to Bash startup files.
- Configures `ANTHROPIC_BASE_URL` for an Anthropic-compatible gateway.
- Supports either `ANTHROPIC_AUTH_TOKEN` or `ANTHROPIC_API_KEY`.
- Sets a default custom model and optional model aliases.
- Backs up an existing Claude Code settings file before modifying it.
- Normalizes mistakenly pasted `/v1/messages` or `/v1/models` URLs back to the gateway base URL.

## Requirements

- Debian 10+ or Debian-based WSL.
- `root` or a user with `sudo`.
- Network access to Debian package mirrors and `https://claude.ai/install.sh`.
- A third-party API gateway that speaks the Anthropic Messages API shape.

## Quick Start

```bash
chmod +x ./install-claude-code-third-api.sh
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

The script prompts for the credential if you do not pass one. For most LLM gateways, choose the Authorization token option.

## Non-Interactive Usage

Authorization header:

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token" \
  --enable-model-discovery
```

X-Api-Key header:

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --api-key "replace-with-your-key"
```

Override the default model:

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token" \
  --model "your/model-id"
```

## Reconfigure Only

If Claude Code is already installed, update only the settings:

```bash
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token"
```

## Options

| Option | Description |
| --- | --- |
| `--base-url URL` | Anthropic-compatible gateway base URL. `/v1/messages` and `/v1/models` are normalized automatically. |
| `--auth-token TOKEN` | Writes `ANTHROPIC_AUTH_TOKEN`. |
| `--api-key KEY` | Writes `ANTHROPIC_API_KEY`. |
| `--model MODEL` | Writes `ANTHROPIC_MODEL`. Defaults to `qwen/qwen3-coder-480b-a35b-instruct`. |
| `--opus-model MODEL` | Writes `ANTHROPIC_DEFAULT_OPUS_MODEL`. |
| `--sonnet-model MODEL` | Writes `ANTHROPIC_DEFAULT_SONNET_MODEL`. |
| `--haiku-model MODEL` | Writes `ANTHROPIC_DEFAULT_HAIKU_MODEL`. |
| `--enable-model-discovery` | Writes `CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=1`. |
| `--settings-file PATH` | Overrides `~/.claude/settings.json`. Useful for tests. |
| `--skip-deps` | Skips Debian dependency installation. |
| `--skip-install` | Skips Claude Code installation and only updates settings. |

Environment variable equivalents are also supported:

```text
ANTHROPIC_BASE_URL
ANTHROPIC_AUTH_TOKEN
ANTHROPIC_API_KEY
ANTHROPIC_MODEL
ANTHROPIC_DEFAULT_OPUS_MODEL
ANTHROPIC_DEFAULT_SONNET_MODEL
ANTHROPIC_DEFAULT_HAIKU_MODEL
CLAUDE_SETTINGS_FILE
```

## Notes

Claude Code expects `ANTHROPIC_BASE_URL` to be the gateway base URL, not the full messages endpoint. If you paste `https://gateway.example.com/v1/messages`, this installer stores `https://gateway.example.com`.

Custom model IDs that do not start with `claude` or `anthropic` may not always appear automatically in Claude Code's `/model` selector. When the selected model is custom, the installer also writes `ANTHROPIC_CUSTOM_MODEL_OPTION`.

This project targets Anthropic-compatible gateways through `ANTHROPIC_BASE_URL`. Platform-specific integrations such as Bedrock, Vertex AI, and Foundry use different Claude Code settings and are intentionally out of scope.

## Test

Syntax check:

```bash
bash -n ./install-claude-code-third-api.sh
```

Configuration-only dry run:

```bash
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --settings-file /tmp/claude-code-settings-test.json \
  --base-url https://gateway.example.com/v1/messages \
  --auth-token test-token
```

## License

MIT
