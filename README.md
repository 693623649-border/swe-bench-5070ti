# 本地 Qwen3.6-27B SWE-bench 验证运行器

本项目在 Windows 上使用 `llama.cpp` 部署 `Qwen3.6-27B-UD-IQ3_XXS.gguf` 模型，并从 WSL2/Docker 中运行 OpenHands SWE-bench 验证评测。

## 目录结构

- `.llm_config/qwen36_iq3_llamacpp.json` - OpenHands 的 LLM 配置，指向本地 OpenAI 兼容接口。
- `smoke_instances.txt` - 两个 SWE-bench 验证实例，用于首次端到端测试。
- `scripts/*.ps1` - Windows 依赖、模型和 llama-server 脚本。
- `scripts/wsl/*.sh` - WSL/OpenHands 安装和评测脚本。

## Windows 环境配置

在 PowerShell 中运行以下命令（WSL/Docker 安装需要使用管理员 PowerShell）：

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\scripts\00-check.ps1
.\scripts\01-install-windows-deps.ps1
```

如果 WSL 仍报告未安装，请在管理员 PowerShell 中运行：

```powershell
.\scripts\01a-enable-wsl-admin.ps1
```

如果 WSL 或 Docker 要求重启，请重启 Windows。然后运行：

```powershell
.\scripts\02-install-llama-cuda.ps1
.\scripts\03-download-model.ps1
```

在单独的 PowerShell 窗口中启动模型服务器：

```powershell
.\scripts\04-start-llama-server.ps1
```

或者在后台启动（带日志输出和就绪状态检测）：

```powershell
.\scripts\04-start-llama-server-background.ps1
```

脚本默认使用 `--reasoning off` 参数，这样 OpenHands 能接收到正常的 assistant 内容，而不是空的 `content` 加上 `reasoning_content`。

在另一个 PowerShell 窗口中验证 API：

```powershell
.\scripts\05-test-llama-api.ps1
```

停止后台服务器：

```powershell
.\scripts\06-stop-llama-server.ps1
```

## WSL/OpenHands 环境配置

确保 Docker Desktop 已启动并与 Ubuntu 集成后：

```bash
cd /mnt/c/Users/wxq69/Documents/local_llm
bash scripts/wsl/10-setup-openhands.sh
bash scripts/wsl/20-smoke-swebench.sh
```

当冒烟测试生成非空的补丁 JSONL 文件和 SWE-bench 报告后，启动完整的验证运行：

```bash
cd /mnt/c/Users/wxq69/Documents/local_llm
bash scripts/wsl/30-full-swebench.sh
```

完整运行使用 `num-workers=1`、`max-iterations=100`，输出目录支持断点续跑。重复执行同一命令会跳过已完成的实例。
如果 WSL 无法解析 `host.docker.internal`，`10-setup-openhands.sh` 会自动检测 Windows 主机的 IP 地址并将其写入 OpenHands 的 LLM 配置。你也可以通过 `LLAMA_BASE_URL=http://<windows-host-ip>:8080/v1` 覆盖该地址。

## 常用默认值

- 模型路径：`D:\models\qwen3.6\Qwen3.6-27B-UD-IQ3_XXS.gguf`
- Windows 端 API 地址：`http://127.0.0.1:8080/v1`
- Docker/WSL 容器端 API 地址：`http://host.docker.internal:8080/v1`
- API 密钥：`local-llm`
- llama.cpp 安装路径：`tools\llama.cpp-cuda`

如果服务器显存不足，可以降低上下文大小或批处理值后重新运行 `04-start-llama-server.ps1`：

```powershell
.\scripts\04-start-llama-server.ps1 -ContextSize 22000 -BatchSize 512 -UBatchSize 128
```
