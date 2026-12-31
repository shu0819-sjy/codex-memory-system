# 更新日志

本项目遵循语义化版本格式。

## [Unreleased]

### 新增

- `scripts/check-repo.ps1`：零依赖仓库体检脚本，校验必需文件、全部 `.ps1` 语法、模板自检结果、密钥与本机绝对路径扫描、`VERSION` 与 `CHANGELOG.md` 一致性；
- `memory/check-memory.ps1` 增加凭据误存检查、残留 `.tmp` 提醒、反向索引检查（未被 `MEMORY.md` 引用的分类文件）以及 Windows PowerShell 5.1 重定向输出时的 UTF-8 编码处理；
- `tests/test_hook.py`：安全钩子的零依赖行为测试；
- CI 在 PowerShell 7 与 Windows PowerShell 5.1 上分别运行体检脚本与自检，并测试带空格路径的安装、`-Force` 备份与 5.1 安装流程。

### 修复

- `install.ps1` 不再硬编码 `powershell` 可执行文件：优先使用当前宿主进程（兼容仅有 PowerShell 7 的机器），找不到时回退到 PATH 上的 `pwsh`/`powershell`；
- `install.ps1` 在重定向输出时切换为 UTF-8，避免 5.1 下中文目录名输出乱码；
- `memory/check-memory.ps1` 的“进行中”标题匹配改为前缀匹配，索引检查同时接受 `\` 与 `/` 两种路径分隔符；
- `hooks/pre_tool_guard.py` 强制以 UTF-8 读写标准输入输出，修复 Windows 非 UTF-8 代码页下中文 JSON 乱码/编码异常；敏感读取命令补充 `cp`、`scp`、`xcopy`、`robocopy`、`Compress-Archive`。

### 文档

- 重写 `README.md`：补充快速开始、目录约定、清理与归档原则、跨设备迁移流程，去除重复说明。

## [0.1.0] - 2026-10-04

### 新增

- 文件型热记忆、分类记忆和冷归档模板；
- `RULES.md` 写入规范和原子替换约束；
- PowerShell 只读自检脚本；
- 安装前备份的 Windows 安装脚本；
- `AGENTS.example.md` 接入示例；
- 可选的 `PreToolUse` 敏感操作安全钩子；
- MIT 许可证和公开发布说明。

### 安全边界

- 默认不自动收集或上传对话内容；
- 默认不启用数据库记忆、第三方同步或网络服务；
- 模板不包含个人记忆、真实密钥、个人项目和本机绝对路径。
