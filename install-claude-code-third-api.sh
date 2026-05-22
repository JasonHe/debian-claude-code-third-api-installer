#!/usr/bin/env bash
set -Eeuo pipefail

INSTALL_URL="https://claude.ai/install.sh"
DEFAULT_MODEL="qwen/qwen3-coder-480b-a35b-instruct"
BASE_URL="${ANTHROPIC_BASE_URL:-}"
AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-}"
API_KEY="${ANTHROPIC_API_KEY:-}"
MODEL="${ANTHROPIC_MODEL:-$DEFAULT_MODEL}"
OPUS_MODEL="${ANTHROPIC_DEFAULT_OPUS_MODEL:-}"
SONNET_MODEL="${ANTHROPIC_DEFAULT_SONNET_MODEL:-}"
HAIKU_MODEL="${ANTHROPIC_DEFAULT_HAIKU_MODEL:-}"
SETTINGS_FILE="${CLAUDE_SETTINGS_FILE:-$HOME/.claude/settings.json}"
ENABLE_MODEL_DISCOVERY=0
SKIP_DEPS=0
SKIP_INSTALL=0

usage() {
  cat <<'EOF'
Install Claude Code on Debian and configure an Anthropic-compatible third-party API endpoint.

Usage:
  ./install-claude-code-third-api.sh --base-url URL [options]

Options:
  --base-url URL                 Third-party Anthropic-compatible API base URL.
  --auth-token TOKEN             Token sent through the Authorization header.
  --api-key KEY                  API key sent through the X-Api-Key header.
  --model MODEL                  Default model ID for Claude Code sessions.
                                 Default: qwen/qwen3-coder-480b-a35b-instruct
  --opus-model MODEL             Model ID used by the opus alias.
  --sonnet-model MODEL           Model ID used by the sonnet alias.
  --haiku-model MODEL            Model ID used by the haiku alias.
  --enable-model-discovery       Ask Claude Code to query the gateway model list.
  --settings-file PATH           Override ~/.claude/settings.json.
  --skip-deps                    Skip apt dependency installation.
  --skip-install                 Skip Claude Code installation and only configure settings.
  -h, --help                     Show this help.

Environment variable equivalents:
  ANTHROPIC_BASE_URL
  ANTHROPIC_AUTH_TOKEN or ANTHROPIC_API_KEY
  ANTHROPIC_MODEL
  ANTHROPIC_DEFAULT_OPUS_MODEL
  ANTHROPIC_DEFAULT_SONNET_MODEL
  ANTHROPIC_DEFAULT_HAIKU_MODEL
  CLAUDE_SETTINGS_FILE

If the base URL or credential is missing in an interactive terminal, the script prompts for it.
EOF
}

log() {
  printf '\n==> %s\n' "$*"
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

require_value() {
  [[ $# -ge 2 && -n "${2:-}" ]] || die "$1 requires a value."
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base-url)
      require_value "$@"
      BASE_URL="$2"
      shift 2
      ;;
    --auth-token)
      require_value "$@"
      AUTH_TOKEN="$2"
      shift 2
      ;;
    --api-key)
      require_value "$@"
      API_KEY="$2"
      shift 2
      ;;
    --model)
      require_value "$@"
      MODEL="$2"
      shift 2
      ;;
    --opus-model)
      require_value "$@"
      OPUS_MODEL="$2"
      shift 2
      ;;
    --sonnet-model)
      require_value "$@"
      SONNET_MODEL="$2"
      shift 2
      ;;
    --haiku-model)
      require_value "$@"
      HAIKU_MODEL="$2"
      shift 2
      ;;
    --enable-model-discovery)
      ENABLE_MODEL_DISCOVERY=1
      shift
      ;;
    --settings-file)
      require_value "$@"
      SETTINGS_FILE="$2"
      shift 2
      ;;
    --skip-deps)
      SKIP_DEPS=1
      shift
      ;;
    --skip-install)
      SKIP_INSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "Unknown option: $1"
      ;;
  esac
done

prompt_if_needed() {
  if [[ -z "$BASE_URL" ]]; then
    [[ -t 0 ]] || die "Missing --base-url or ANTHROPIC_BASE_URL."
    read -r -p "Third-party Anthropic-compatible API base URL: " BASE_URL
  fi

  if [[ -z "$AUTH_TOKEN" && -z "$API_KEY" ]]; then
    [[ -t 0 ]] || die "Provide --auth-token, --api-key, ANTHROPIC_AUTH_TOKEN, or ANTHROPIC_API_KEY."
    printf '\nChoose the credential header your gateway expects:\n'
    printf '  1) Authorization token (recommended for LLM gateways)\n'
    printf '  2) X-Api-Key\n'
    read -r -p "Auth mode [1]: " auth_mode
    auth_mode="${auth_mode:-1}"
    case "$auth_mode" in
      1)
        read -r -s -p "Authorization token: " AUTH_TOKEN
        printf '\n'
        ;;
      2)
        read -r -s -p "API key: " API_KEY
        printf '\n'
        ;;
      *)
        die "Unsupported auth mode: $auth_mode"
        ;;
    esac
  fi
}

normalize_base_url() {
  local original_base_url
  original_base_url="${BASE_URL%/}"
  BASE_URL="$original_base_url"

  case "$BASE_URL" in
    */v1/messages)
      BASE_URL="${BASE_URL%/v1/messages}"
      ;;
    */v1/models)
      BASE_URL="${BASE_URL%/v1/models}"
      ;;
  esac

  if [[ "$BASE_URL" != "$original_base_url" ]]; then
    log "Normalized API endpoint to gateway base URL: $BASE_URL"
  fi
}

validate_inputs() {
  [[ -n "$BASE_URL" ]] || die "The API base URL cannot be empty."
  case "$BASE_URL" in
    http://*|https://*)
      ;;
    *)
      die "The API base URL must start with http:// or https://."
      ;;
  esac

  if [[ -n "$AUTH_TOKEN" && -n "$API_KEY" ]]; then
    die "Use either an auth token or an API key, not both."
  fi
  [[ -n "$AUTH_TOKEN" || -n "$API_KEY" ]] || die "A third-party API credential is required."
}

apt_command() {
  if [[ "$(id -u)" -eq 0 ]]; then
    printf '%s\n' "apt-get"
    return
  fi

  command -v sudo >/dev/null 2>&1 || die "Run as root or install sudo before installing Debian packages."
  printf '%s\n' "sudo apt-get"
}

install_dependencies() {
  command -v apt-get >/dev/null 2>&1 || die "This script expects Debian with apt-get."

  local apt_cmd
  apt_cmd="$(apt_command)"

  log "Refreshing Debian package metadata"
  # shellcheck disable=SC2086
  $apt_cmd update

  log "Installing Debian dependencies"
  # shellcheck disable=SC2086
  $apt_cmd install -y ca-certificates curl git python3 ripgrep
}

install_claude_code() {
  command -v curl >/dev/null 2>&1 || die "curl is required. Re-run without --skip-deps or install curl first."

  local installer
  installer="$(mktemp)"

  log "Downloading the Claude Code native installer"
  curl -fsSL "$INSTALL_URL" -o "$installer"

  log "Installing Claude Code"
  bash "$installer"
  rm -f "$installer"
}

ensure_local_bin_path() {
  local local_bin
  local rc_file
  local_bin="$HOME/.local/bin"

  [[ -d "$local_bin" ]] || return 0

  case ":$PATH:" in
    *":$local_bin:"*)
      ;;
    *)
      export PATH="$local_bin:$PATH"
      ;;
  esac

  for rc_file in "$HOME/.profile" "$HOME/.bashrc"; do
    touch "$rc_file"
    if ! grep -Fqs '$HOME/.local/bin:$PATH' "$rc_file"; then
      cat >> "$rc_file" <<'EOF'

# Added by the Claude Code third-party API installer.
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
EOF
    fi
  done
}

backup_settings_if_needed() {
  if [[ -f "$SETTINGS_FILE" ]]; then
    local backup
    backup="${SETTINGS_FILE}.bak.$(date +%Y%m%d%H%M%S)"
    cp "$SETTINGS_FILE" "$backup"
    chmod 600 "$backup" 2>/dev/null || true
    log "Backed up existing settings to $backup"
  fi
}

configure_settings() {
  command -v python3 >/dev/null 2>&1 || die "python3 is required. Re-run without --skip-deps or install python3 first."

  backup_settings_if_needed

  log "Writing Claude Code third-party API settings"
  CLAUDE_CFG_SETTINGS_FILE="$SETTINGS_FILE" \
  CLAUDE_CFG_BASE_URL="$BASE_URL" \
  CLAUDE_CFG_AUTH_TOKEN="$AUTH_TOKEN" \
  CLAUDE_CFG_API_KEY="$API_KEY" \
  CLAUDE_CFG_MODEL="$MODEL" \
  CLAUDE_CFG_OPUS_MODEL="$OPUS_MODEL" \
  CLAUDE_CFG_SONNET_MODEL="$SONNET_MODEL" \
  CLAUDE_CFG_HAIKU_MODEL="$HAIKU_MODEL" \
  CLAUDE_CFG_ENABLE_MODEL_DISCOVERY="$ENABLE_MODEL_DISCOVERY" \
  python3 - <<'PY'
import json
import os
from pathlib import Path

path = Path(os.environ["CLAUDE_CFG_SETTINGS_FILE"]).expanduser()
path.parent.mkdir(parents=True, exist_ok=True)

if path.exists():
    try:
        settings = json.loads(path.read_text(encoding="utf-8") or "{}")
    except json.JSONDecodeError as exc:
        raise SystemExit(f"Existing Claude settings are not valid JSON: {exc}") from exc
else:
    settings = {}

if not isinstance(settings, dict):
    raise SystemExit("Existing Claude settings JSON must contain an object at the top level.")

env = settings.setdefault("env", {})
if not isinstance(env, dict):
    raise SystemExit('Existing Claude settings field "env" must be an object.')

env["ANTHROPIC_BASE_URL"] = os.environ["CLAUDE_CFG_BASE_URL"]

auth_token = os.environ.get("CLAUDE_CFG_AUTH_TOKEN", "")
api_key = os.environ.get("CLAUDE_CFG_API_KEY", "")
if auth_token:
    env["ANTHROPIC_AUTH_TOKEN"] = auth_token
    env.pop("ANTHROPIC_API_KEY", None)
else:
    env["ANTHROPIC_API_KEY"] = api_key
    env.pop("ANTHROPIC_AUTH_TOKEN", None)

optional_env = {
    "ANTHROPIC_MODEL": os.environ.get("CLAUDE_CFG_MODEL", ""),
    "ANTHROPIC_DEFAULT_OPUS_MODEL": os.environ.get("CLAUDE_CFG_OPUS_MODEL", ""),
    "ANTHROPIC_DEFAULT_SONNET_MODEL": os.environ.get("CLAUDE_CFG_SONNET_MODEL", ""),
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": os.environ.get("CLAUDE_CFG_HAIKU_MODEL", ""),
}
for key, value in optional_env.items():
    if value:
        env[key] = value

model = optional_env["ANTHROPIC_MODEL"]
if model and not model.startswith(("anthropic", "claude")):
    env["ANTHROPIC_CUSTOM_MODEL_OPTION"] = model

if os.environ.get("CLAUDE_CFG_ENABLE_MODEL_DISCOVERY") == "1":
    env["CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY"] = "1"

tmp_path = path.with_name(f"{path.name}.tmp")
tmp_path.write_text(json.dumps(settings, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
os.chmod(tmp_path, 0o600)
tmp_path.replace(path)
PY

  chmod 600 "$SETTINGS_FILE"
}

print_version_if_available() {
  local claude_bin=""

  if command -v claude >/dev/null 2>&1; then
    claude_bin="$(command -v claude)"
  elif [[ -x "$HOME/.local/bin/claude" ]]; then
    claude_bin="$HOME/.local/bin/claude"
  fi

  if [[ -n "$claude_bin" ]]; then
    log "Claude Code version"
    "$claude_bin" --version || true
  else
    log "Claude Code binary was not found in the current shell PATH"
    printf 'Open a new shell and run: claude --version\n'
  fi
}

prompt_if_needed
normalize_base_url
validate_inputs

if [[ "$SKIP_DEPS" -eq 0 ]]; then
  install_dependencies
fi

if [[ "$SKIP_INSTALL" -eq 0 ]]; then
  install_claude_code
fi

ensure_local_bin_path
configure_settings
print_version_if_available

log "Configuration complete"
printf 'Settings file: %s\n' "$SETTINGS_FILE"
printf 'API base URL: %s\n' "$BASE_URL"
if [[ -n "$MODEL" ]]; then
  printf 'Default model: %s\n' "$MODEL"
fi
printf 'Start Claude Code with: claude\n'
