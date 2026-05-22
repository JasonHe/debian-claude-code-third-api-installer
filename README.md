# Debian Claude Code Third-Party API Installer

A one-click installer for WSL Debian and Debian-like Linux systems that installs [Claude Code](https://claude.ai/code) and configures an Anthropic-compatible third-party API gateway.

中文说明见 [README.zh-CN.md](README.zh-CN.md).

## What It Does

- Installs Debian dependencies with `apt-get`.
- Runs the official Claude Code native Linux installer.
- Detects WSL/Debian and warns when running elsewhere.
- Ensures `~/.local/bin` is available in the current shell and, by default, in Bash startup files.
- Configures `~/.claude/settings.json` for a third-party Anthropic-compatible gateway.
- Supports either `ANTHROPIC_AUTH_TOKEN` or `ANTHROPIC_API_KEY`.
- Sets the default model to `qwen/qwen3-coder-480b-a35b-instruct` unless overridden.
- Preserves existing Claude Code settings and only updates related `env` keys.
- Backs up existing settings only when the generated settings actually change.
- Normalizes pasted `/v1/messages` or `/v1/models` URLs back to the gateway base URL.
- Avoids printing secrets in normal output or dry-run output.

## Requirements

- WSL Debian, Debian, or a Debian-like Linux system with `apt-get`.
- `root` or a user with `sudo` for dependency installation.
- Network access to Debian package mirrors and `https://claude.ai/install.sh`.
- A third-party API gateway compatible with the Anthropic Messages API shape.

## Quick Start

```bash
chmod +x ./install-claude-code-third-api.sh
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

The script prompts for a credential when one is not provided. For most LLM gateways, choose the `Authorization token` option.

## Safer Credential Handling

For manual installation, prefer the interactive prompt because token input is hidden:

```bash
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

For automation, prefer environment variables injected by your shell, CI secret store, or password manager:

```bash
ANTHROPIC_BASE_URL="https://gateway.example.com" \
ANTHROPIC_AUTH_TOKEN="replace-with-your-token" \
./install-claude-code-third-api.sh --enable-model-discovery
```

Avoid passing real credentials directly as command-line arguments when possible, because they may appear in shell history or process lists. Do not run this script with `bash -x` while providing real credentials.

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

## Dry Run

Preview what would happen without installing dependencies, running the Claude Code installer, or writing settings:

```bash
./install-claude-code-third-api.sh \
  --dry-run \
  --base-url "https://gateway.example.com/v1/messages" \
  --auth-token "test-token"
```

Dry-run output reports which credential type is set, but not the credential value.

## Options

| Option | Description |
| --- | --- |
| `--base-url URL` | Anthropic-compatible gateway base URL. `/v1/messages` and `/v1/models` are normalized automatically. |
| `--auth-token TOKEN` | Writes `ANTHROPIC_AUTH_TOKEN`. Mutually exclusive with `--api-key`. |
| `--api-key KEY` | Writes `ANTHROPIC_API_KEY`. Mutually exclusive with `--auth-token`. |
| `--model MODEL` | Writes `ANTHROPIC_MODEL`. Defaults to `qwen/qwen3-coder-480b-a35b-instruct`. |
| `--opus-model MODEL` | Writes `ANTHROPIC_DEFAULT_OPUS_MODEL`. |
| `--sonnet-model MODEL` | Writes `ANTHROPIC_DEFAULT_SONNET_MODEL`. |
| `--haiku-model MODEL` | Writes `ANTHROPIC_DEFAULT_HAIKU_MODEL`. |
| `--enable-model-discovery` | Writes `CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=1`. |
| `--settings-file PATH` | Overrides `~/.claude/settings.json`. Useful for tests. |
| `--skip-deps` | Skips Debian dependency installation. |
| `--skip-install` | Skips Claude Code installation and only updates settings. |
| `--dry-run` | Shows planned actions without installing or writing settings. |
| `--no-shell-profile` | Does not modify `~/.profile` or `~/.bashrc` for PATH setup. |
| `--force-install` | Runs the Claude Code installer even if `claude --version` already works. |
| `-y`, `--yes` | Assumes yes for non-sensitive prompts. |
| `-h`, `--help` | Shows help. |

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

Configuration-only test with a temporary settings file:

```bash
tmpdir="$(mktemp -d)"
ANTHROPIC_BASE_URL="https://gateway.example.com/v1/messages" \
ANTHROPIC_AUTH_TOKEN="test-token" \
ANTHROPIC_MODEL="test-model" \
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --no-shell-profile \
  --settings-file "$tmpdir/settings.json"
```

Dry-run test:

```bash
./install-claude-code-third-api.sh \
  --dry-run \
  --skip-deps \
  --skip-install \
  --settings-file /tmp/claude-code-settings-test.json \
  --base-url https://gateway.example.com/v1/messages \
  --auth-token test-token
```

## License

MIT
