# Debian Claude Code 第三方 API 一键安装器

一个面向 WSL Debian 和 Debian-like Linux 的一键安装脚本，用于安装 [Claude Code](https://claude.ai/code)，并配置兼容 Anthropic Messages API 形态的第三方网关。

English documentation: [README.md](README.md)

## 脚本会做什么

- 使用 `apt-get` 安装 Debian 依赖。
- 调用官方 Claude Code 原生 Linux 安装器。
- 检测 WSL/Debian 环境；如果不是目标环境，会给出警告但在 `apt-get` 可用时继续。
- 确保当前 shell 可使用 `~/.local/bin`，默认也会把它写入 Bash 启动文件。
- 把第三方 Anthropic 兼容网关配置写入 `~/.claude/settings.json`。
- 支持 `ANTHROPIC_AUTH_TOKEN` 或 `ANTHROPIC_API_KEY` 两种认证方式。
- 默认模型为 `qwen/qwen3-coder-480b-a35b-instruct`，也可以用参数覆盖。
- 保留已有 Claude Code 设置，只更新相关 `env` 字段。
- 只有配置内容确实变化时才备份旧 settings 文件。
- 自动把误传的 `/v1/messages` 或 `/v1/models` 接口地址收敛为网关根地址。
- 正常输出和 dry-run 输出都不会打印密钥值。

## 环境要求

- WSL Debian、Debian，或带 `apt-get` 的 Debian-like Linux。
- 使用 root 运行，或当前用户具备 `sudo` 权限。
- 能访问 Debian 软件源和 `https://claude.ai/install.sh`。
- 有一个兼容 Anthropic Messages API 形态的第三方 API 网关。

## 快速开始

```bash
chmod +x ./install-claude-code-third-api.sh
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

如果没有提前提供凭据，脚本会交互式询问。大多数 LLM 网关建议选择 `Authorization token`。

## 更安全地处理密钥

手工安装时，推荐直接使用交互提示，因为 token 输入会隐藏：

```bash
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

自动化场景推荐从 shell、CI secret store 或密码管理器注入环境变量：

```bash
ANTHROPIC_BASE_URL="https://gateway.example.com" \
ANTHROPIC_AUTH_TOKEN="replace-with-your-token" \
./install-claude-code-third-api.sh --enable-model-discovery
```

尽量不要把真实密钥直接作为命令行参数传入，因为它可能出现在 shell history 或进程列表里。提供真实密钥时不要用 `bash -x` 运行脚本。

## 非交互用法

使用 `Authorization` 头：

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token" \
  --enable-model-discovery
```

使用 `X-Api-Key` 头：

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --api-key "replace-with-your-key"
```

覆盖默认模型：

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token" \
  --model "your/model-id"
```

## 只重新配置

如果 Claude Code 已经安装过，可以只更新第三方 API 配置：

```bash
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token"
```

## Dry run 预览

只预览将执行的步骤，不安装依赖、不运行 Claude Code 安装器、不写入 settings：

```bash
./install-claude-code-third-api.sh \
  --dry-run \
  --base-url "https://gateway.example.com/v1/messages" \
  --auth-token "test-token"
```

Dry run 只会显示已设置的凭据类型，不会显示凭据值。

## 常用参数

| 参数 | 作用 |
| --- | --- |
| `--base-url URL` | 第三方 Anthropic 兼容接口根地址；误传 `/v1/messages` 或 `/v1/models` 时会自动收敛。 |
| `--auth-token TOKEN` | 写入 `ANTHROPIC_AUTH_TOKEN`；不能和 `--api-key` 同时使用。 |
| `--api-key KEY` | 写入 `ANTHROPIC_API_KEY`；不能和 `--auth-token` 同时使用。 |
| `--model MODEL` | 写入 `ANTHROPIC_MODEL`，默认是 `qwen/qwen3-coder-480b-a35b-instruct`。 |
| `--opus-model MODEL` | 写入 `ANTHROPIC_DEFAULT_OPUS_MODEL`。 |
| `--sonnet-model MODEL` | 写入 `ANTHROPIC_DEFAULT_SONNET_MODEL`。 |
| `--haiku-model MODEL` | 写入 `ANTHROPIC_DEFAULT_HAIKU_MODEL`。 |
| `--enable-model-discovery` | 写入 `CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=1`。 |
| `--settings-file PATH` | 覆盖默认的 `~/.claude/settings.json` 路径，常用于测试。 |
| `--skip-deps` | 跳过 Debian 依赖安装。 |
| `--skip-install` | 跳过 Claude Code 安装，只更新配置。 |
| `--dry-run` | 只展示计划动作，不安装、不写配置。 |
| `--no-shell-profile` | 不修改 `~/.profile` 或 `~/.bashrc` 中的 PATH。 |
| `--force-install` | 即使 `claude --version` 已可用，也重新运行 Claude Code 安装器。 |
| `-y`, `--yes` | 对非敏感提示默认确认。 |
| `-h`, `--help` | 查看帮助。 |

也支持这些环境变量：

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

## 说明

Claude Code 需要的 `ANTHROPIC_BASE_URL` 是网关根地址，不是完整 messages endpoint。如果你输入 `https://gateway.example.com/v1/messages`，脚本会实际保存 `https://gateway.example.com`。

不以 `claude` 或 `anthropic` 开头的自定义模型 ID 不一定会自动出现在 Claude Code 的 `/model` 选择器里。脚本在检测到自定义模型时，也会写入 `ANTHROPIC_CUSTOM_MODEL_OPTION`。

本项目只针对通过 `ANTHROPIC_BASE_URL` 接入的 Anthropic 兼容网关。Bedrock、Vertex AI、Foundry 等平台专用接入方式使用不同的 Claude Code 配置项，不在本脚本范围内。

## 测试

语法检查：

```bash
bash -n ./install-claude-code-third-api.sh
```

使用临时 settings 文件做只配置测试：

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

Dry run 测试：

```bash
./install-claude-code-third-api.sh \
  --dry-run \
  --skip-deps \
  --skip-install \
  --settings-file /tmp/claude-code-settings-test.json \
  --base-url https://gateway.example.com/v1/messages \
  --auth-token test-token
```

## 许可证

MIT
