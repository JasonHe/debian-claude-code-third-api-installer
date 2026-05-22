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
DRY_RUN=0
NO_SHELL_PROFILE=0
FORCE_INSTALL=0
ASSUME_YES=0
INSTALLER_FILE=""

usage() {
  cat <<'EOF'
Install Claude Code on WSL Debian and configure an Anthropic-compatible third-party API endpoint.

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
  --dry-run                      Show planned actions without installing or writing settings.
  --no-shell-profile             Do not modify ~/.profile or ~/.bashrc for PATH setup.
  --force-install                Run the Claude Code installer even if claude already exists.
  -y, --yes                      Assume yes for non-sensitive prompts.
  -h, --help                     Show this help.

Environment variable equivalents:
  ANTHROPIC_BASE_URL
  ANTHROPIC_AUTH_TOKEN or ANTHROPIC_API_KEY
  ANTHROPIC_MODEL
  ANTHROPIC_DEFAULT_OPUS_MODEL
  ANTHROPIC_DEFAULT_SONNET_MODEL
  ANTHROPIC_DEFAULT_HAIKU_MODEL
  CLAUDE_SETTINGS_FILE

Security notes:
  Prefer interactive hidden input or environment variables for real credentials.
  Passing credentials as command-line arguments may expose them in shell history or process lists.
  Do not run this script with bash -x when providing real credentials.

If the base URL or credential is missing in an interactive terminal, the script prompts for it.
EOF
}

log() {
  printf '\n==> %s\n' "$*"
}

warn() {
  printf 'Warning: %s\n' "$*" >&2
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

cleanup() {
  if [[ -n "$INSTALLER_FILE" && -f "$INSTALLER_FILE" ]]; then
    rm -f "$INSTALLER_FILE"
  fi
}
trap cleanup EXIT

require_value() {
  [[ $# -ge 2 && -n "${2:-}" ]] || die "$1 requires a value."
}

parse_args() {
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
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      --no-shell-profile)
        NO_SHELL_PROFILE=1
        shift
        ;;
      --force-install)
        FORCE_INSTALL=1
        shift
        ;;
      -y|--yes)
        ASSUME_YES=1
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
}

detect_environment() {
  command -v apt-get >/dev/null 2>&1 || die "This script expects Debian or a Debian-like system with apt-get."

  local os_id=""
  local os_like=""
  if [[ -r /etc/os-release ]]; then
    os_id="$(. /etc/os-release && printf '%s' "${ID:-}")"
    os_like="$(. /etc/os-release && printf '%s' "${ID_LIKE:-}")"
  fi

  if [[ "$os_id" != "debian" && "$os_like" != *debian* ]]; then
    warn "This script is designed for WSL Debian; detected '${os_id:-unknown}'. Continuing because apt-get is available."
  fi

  local kernel_release=""
  if [[ -r /proc/sys/kernel/osrelease ]]; then
    kernel_release="$(tr '[:upper:]' '[:lower:]' </proc/sys/kernel/osrelease)"
  fi

  if [[ "$kernel_release" != *microsoft* && "$kernel_release" != *wsl* && -z "${WSL_DISTRO_NAME:-}" && -z "${WSL_INTEROP:-}" ]]; then
    warn "WSL was not detected. Continuing, but this installer is tuned for WSL Debian."
  fi

  if [[ "$(id -u)" -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || die "Run as root or install sudo before installing Debian packages."
  fi
}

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

run_apt_get() {
  if [[ "$(id -u)" -eq 0 ]]; then
    DEBIAN_FRONTEND=noninteractive apt-get "$@"
  else
    sudo env DEBIAN_FRONTEND=noninteractive apt-get "$@"
  fi
}

install_dependencies() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "Dry run: would refresh Debian package metadata and install ca-certificates curl git python3 ripgrep"
    return
  fi

  log "Refreshing Debian package metadata"
  run_apt_get update || die "apt-get update failed. Check network connectivity, apt locks, or rerun with --skip-deps."

  log "Installing Debian dependencies"
  run_apt_get install -y ca-certificates curl git python3 ripgrep || die "apt-get install failed. Check apt output above or rerun with --skip-deps after installing dependencies manually."
}

claude_bin_path() {
  if command -v claude >/dev/null 2>&1; then
    command -v claude
  elif [[ -x "$HOME/.local/bin/claude" ]]; then
    printf '%s\n' "$HOME/.local/bin/claude"
  fi
}

install_claude_code() {
  command -v curl >/dev/null 2>&1 || die "curl is required. Re-run without --skip-deps or install curl first."

  local existing_claude
  existing_claude="$(claude_bin_path || true)"
  if [[ -n "$existing_claude" && "$FORCE_INSTALL" -eq 0 ]]; then
    if "$existing_claude" --version >/dev/null 2>&1; then
      log "Claude Code is already installed; skipping installer"
      return
    fi
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "Dry run: would download and run the Claude Code native installer"
    return
  fi

  INSTALLER_FILE="$(mktemp)"

  log "Downloading the Claude Code native installer"
  curl -fsSL --proto '=https' --tlsv1.2 "$INSTALL_URL" -o "$INSTALLER_FILE" || die "Failed to download the Claude Code installer. Check network access to $INSTALL_URL."

  log "Installing Claude Code"
  bash "$INSTALLER_FILE" || die "Claude Code installer failed. Review the installer output above."
}

profile_path_block() {
  cat <<'EOF'
# >>> claude-code-third-api-installer >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
# <<< claude-code-third-api-installer <<<
EOF
}

ensure_profile_path_block() {
  local rc_file="$1"
  local begin_marker="# >>> claude-code-third-api-installer >>>"
  local end_marker="# <<< claude-code-third-api-installer <<<"
  local tmp_file

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "Dry run: would ensure $HOME/.local/bin is present in $rc_file"
    return
  fi

  touch "$rc_file"
  if grep -Fqs "$begin_marker" "$rc_file"; then
    tmp_file="$(mktemp)"
    python3 - "$rc_file" "$tmp_file" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
tmp_path = Path(sys.argv[2])
begin = "# >>> claude-code-third-api-installer >>>"
end = "# <<< claude-code-third-api-installer <<<"
block = """# >>> claude-code-third-api-installer >>>
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
# <<< claude-code-third-api-installer <<<"""
text = path.read_text(encoding="utf-8")
start = text.find(begin)
stop = text.find(end, start)
if start != -1 and stop != -1:
    stop += len(end)
    text = text[:start].rstrip() + "\n\n" + block + text[stop:]
elif start == -1:
    text = text.rstrip() + "\n\n" + block + "\n"
tmp_path.write_text(text, encoding="utf-8")
tmp_path.replace(path)
PY
  elif ! grep -Fqs '$HOME/.local/bin:$PATH' "$rc_file"; then
    {
      printf '\n'
      profile_path_block
    } >> "$rc_file"
  fi
}

ensure_local_bin_path() {
  local local_bin
  local rc_file
  local_bin="$HOME/.local/bin"

  [[ -d "$local_bin" || "$DRY_RUN" -eq 1 ]] || return 0

  case ":$PATH:" in
    *":$local_bin:"*)
      ;;
    *)
      export PATH="$local_bin:$PATH"
      ;;
  esac

  if [[ "$NO_SHELL_PROFILE" -eq 1 ]]; then
    log "Skipping shell profile PATH update"
    printf 'If needed, add this to your shell profile:\n  export PATH="$HOME/.local/bin:$PATH"\n'
    return
  fi

  command -v python3 >/dev/null 2>&1 || die "python3 is required for shell profile updates. Re-run without --skip-deps or install python3 first."

  for rc_file in "$HOME/.profile" "$HOME/.bashrc"; do
    ensure_profile_path_block "$rc_file"
  done
}

configure_settings() {
  command -v python3 >/dev/null 2>&1 || die "python3 is required. Re-run without --skip-deps or install python3 first."

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "Dry run: would update Claude Code settings"
  else
    log "Writing Claude Code third-party API settings"
  fi

  CLAUDE_CFG_SETTINGS_FILE="$SETTINGS_FILE" \
  CLAUDE_CFG_BASE_URL="$BASE_URL" \
  CLAUDE_CFG_AUTH_TOKEN="$AUTH_TOKEN" \
  CLAUDE_CFG_API_KEY="$API_KEY" \
  CLAUDE_CFG_MODEL="$MODEL" \
  CLAUDE_CFG_OPUS_MODEL="$OPUS_MODEL" \
  CLAUDE_CFG_SONNET_MODEL="$SONNET_MODEL" \
  CLAUDE_CFG_HAIKU_MODEL="$HAIKU_MODEL" \
  CLAUDE_CFG_ENABLE_MODEL_DISCOVERY="$ENABLE_MODEL_DISCOVERY" \
  CLAUDE_CFG_DRY_RUN="$DRY_RUN" \
  python3 - <<'PY'
import copy
import json
import os
from pathlib import Path

path = Path(os.environ["CLAUDE_CFG_SETTINGS_FILE"]).expanduser()
dry_run = os.environ.get("CLAUDE_CFG_DRY_RUN") == "1"

if path.exists():
    try:
        settings = json.loads(path.read_text(encoding="utf-8") or "{}")
    except json.JSONDecodeError as exc:
        raise SystemExit(f"Existing Claude settings are not valid JSON: {exc}") from exc
else:
    settings = {}

if not isinstance(settings, dict):
    raise SystemExit("Existing Claude settings JSON must contain an object at the top level.")

original_settings = copy.deepcopy(settings)
env = settings.setdefault("env", {})
if not isinstance(env, dict):
    raise SystemExit('Existing Claude settings field "env" must be an object.')

env["ANTHROPIC_BASE_URL"] = os.environ["CLAUDE_CFG_BASE_URL"]

auth_token = os.environ.get("CLAUDE_CFG_AUTH_TOKEN", "")
api_key = os.environ.get("CLAUDE_CFG_API_KEY", "")
if auth_token:
    env["ANTHROPIC_AUTH_TOKEN"] = auth_token
    env.pop("ANTHROPIC_API_KEY", None)
    credential_name = "ANTHROPIC_AUTH_TOKEN"
else:
    env["ANTHROPIC_API_KEY"] = api_key
    env.pop("ANTHROPIC_AUTH_TOKEN", None)
    credential_name = "ANTHROPIC_API_KEY"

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

changed = settings != original_settings

if dry_run:
    print(f"Settings file: {path}")
    print(f"Would update: ANTHROPIC_BASE_URL, {credential_name}, ANTHROPIC_MODEL")
    print(f"Credential: {credential_name} is set")
    print("Settings change: yes" if changed else "Settings change: no")
    raise SystemExit(0)

path.parent.mkdir(parents=True, exist_ok=True)
os.chmod(path.parent, 0o700)

if not changed:
    if path.exists():
        os.chmod(path, 0o600)
    print("Settings already up to date")
    raise SystemExit(0)

if path.exists():
    import datetime
    timestamp = datetime.datetime.now().strftime("%Y%m%d%H%M%S")
    backup_path = path.with_name(f"{path.name}.bak.{timestamp}")
    backup_path.write_bytes(path.read_bytes())
    os.chmod(backup_path, 0o600)
    print(f"Backed up existing settings to {backup_path}")

tmp_path = path.with_name(f"{path.name}.tmp.{os.getpid()}")
tmp_path.write_text(json.dumps(settings, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
os.chmod(tmp_path, 0o600)
tmp_path.replace(path)
os.chmod(path, 0o600)
print("Settings updated")
PY
}

print_version_if_available() {
  local claude_bin=""
  claude_bin="$(claude_bin_path || true)"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    if [[ -n "$claude_bin" ]]; then
      log "Dry run: would verify Claude Code version with $claude_bin --version"
    else
      log "Dry run: would verify Claude Code version after installation"
    fi
    return
  fi

  if [[ -n "$claude_bin" ]]; then
    log "Claude Code version"
    "$claude_bin" --version || true
  else
    log "Claude Code binary was not found in the current shell PATH"
    printf 'Open a new shell and run: claude --version\n'
  fi
}

credential_name() {
  if [[ -n "$AUTH_TOKEN" ]]; then
    printf '%s\n' "ANTHROPIC_AUTH_TOKEN"
  else
    printf '%s\n' "ANTHROPIC_API_KEY"
  fi
}

print_next_steps() {
  log "Configuration complete"
  printf 'Settings file: %s\n' "$SETTINGS_FILE"
  printf 'API base URL: %s\n' "$BASE_URL"
  printf 'Credential: %s is set\n' "$(credential_name)"
  if [[ -n "$MODEL" ]]; then
    printf 'Default model: %s\n' "$MODEL"
  fi
  printf '\nRun:\n  claude --version\n  claude\n'
}

main() {
  parse_args "$@"
  detect_environment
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
  print_next_steps
}

main "$@"
