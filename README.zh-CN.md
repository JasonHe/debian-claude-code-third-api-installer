# Debian Claude Code 第三方 API 一键安装器

一个面向 Debian 和 WSL 的 Claude Code 一键安装脚本，同时把兼容 Anthropic Messages API 的第三方网关写入 Claude Code 用户设置。

English documentation: [README.md](README.md)

## 直接运行

```bash
chmod +x ./install-claude-code-third-api.sh
./install-claude-code-third-api.sh --base-url https://gateway.example.com
```

脚本会：

1. 用 `apt` 安装 `ca-certificates`、`curl`、`git`、`python3`、`ripgrep`。
2. 调用 Claude Code 原生安装器。
3. 确保 `~/.local/bin` 在 Bash 启动后的 `PATH` 里。
4. 询问凭据写入方式。
5. 默认把模型设置为 `qwen/qwen3-coder-480b-a35b-instruct`。
6. 把配置合并写入 `~/.claude/settings.json`。
7. 把设置文件权限收紧到当前用户可读写。

交互模式下优先选择 `Authorization token`。如果你的第三方服务明确要求 `X-Api-Key`，选择第二项。

## 自动化运行

使用 `Authorization` 头：

```bash
ANTHROPIC_BASE_URL="https://gateway.example.com" \
ANTHROPIC_AUTH_TOKEN="replace-with-your-token" \
./install-claude-code-third-api.sh \
  --enable-model-discovery
```

默认模型会写成 `qwen/qwen3-coder-480b-a35b-instruct`。如果你的网关使用其他模型 ID，在安装时传入 `--model` 覆盖：

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token" \
  --model "your/model-id"
```

`--base-url` 建议传网关根地址，例如 `https://gateway.example.com`。如果误传成完整消息端点，例如 `https://gateway.example.com/v1/messages`，脚本会自动收敛回根地址，避免 Claude Code 再拼一次接口路径。

qwen 这类自定义模型 ID 不会总是自动出现在 Claude Code 的 `/model` 选择器里。脚本在默认使用 qwen 模型时也会写入自定义模型选项，方便后续从选择器重新选回它。

使用 `X-Api-Key` 头：

```bash
./install-claude-code-third-api.sh \
  --base-url "https://gateway.example.com" \
  --api-key "replace-with-your-key"
```

交互输入更适合手工安装，自动化场景建议从你的密钥管理方式注入环境变量，不要把真实密钥写进脚本文件。

## 常用参数

| 参数 | 作用 |
| --- | --- |
| `--base-url URL` | 第三方 Anthropic 兼容接口根地址；误传 `/v1/messages` 或 `/v1/models` 时会自动收敛 |
| `--auth-token TOKEN` | 写入 `ANTHROPIC_AUTH_TOKEN` |
| `--api-key KEY` | 写入 `ANTHROPIC_API_KEY` |
| `--model MODEL` | 为每次 Claude Code 会话设置默认模型，默认是 `qwen/qwen3-coder-480b-a35b-instruct` |
| `--opus-model MODEL` | 固定 `opus` 别名使用的模型 |
| `--sonnet-model MODEL` | 固定 `sonnet` 别名使用的模型 |
| `--haiku-model MODEL` | 固定 `haiku` 别名使用的模型 |
| `--enable-model-discovery` | 允许 Claude Code 从网关发现模型 |
| `--skip-deps` | 跳过 Debian 依赖安装 |
| `--skip-install` | 只改配置，不重新安装 Claude Code |

## 重新配置

已经安装过 Claude Code 时，可以只更新第三方 API 配置：

```bash
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --base-url "https://gateway.example.com" \
  --auth-token "replace-with-your-token"
```

如果 `~/.claude/settings.json` 已存在，脚本会先生成带时间戳的备份，再合并 `env` 配置。脚本只支持走 `ANTHROPIC_BASE_URL` 的 Anthropic 兼容网关；Bedrock、Vertex AI、Foundry 这类平台专用接入方式需要按各自的 Claude Code 配置项单独处理。

## 测试

语法检查：

```bash
bash -n ./install-claude-code-third-api.sh
```

只写临时配置、不安装依赖和 Claude Code：

```bash
./install-claude-code-third-api.sh \
  --skip-deps \
  --skip-install \
  --settings-file /tmp/claude-code-settings-test.json \
  --base-url https://gateway.example.com/v1/messages \
  --auth-token test-token
```

## 许可证

MIT
