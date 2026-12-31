# Codex 文件型记忆系统模板

一个轻量、可审计、可迁移的 Codex 记忆系统模板：纯文件存储，不依赖数据库，不上传对话内容，也不会自动把所有聊天写入记忆。

当前版本：`0.1.0`。许可证：MIT。

每次 push 或 Pull Request 都会在 `windows-latest` 上自动运行结构检查、脚本语法校验、安装测试和脱敏扫描。

## 快速开始

在仓库根目录运行（Windows PowerShell 5.1 与 PowerShell 7 均可）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

默认安装到 `%USERPROFILE%\.codex-memory`，也可以指定目录：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -InstallRoot 'D:\你的路径\memory'
```

- 目标目录已存在时脚本会停止；确认替换时加 `-Force`，旧目录会先改名备份为 `<目录>.bak-yyyyMMdd-HHmmss`。
- 安装后会立刻运行自检；自检失败会删除新目录并恢复原备份。
- 安装完成后，把 `AGENTS.example.md` 的内容合并进你的 `AGENTS.md`，并将 `<MEMORY_ROOT>` 替换为实际安装目录：

```text
每个新会话先读取 <MEMORY_ROOT>\MEMORY.md。
按 MEMORY.md 的分类索引读取最多两个相关分类文件。
写入记忆前读取 <MEMORY_ROOT>\RULES.md。
禁止全量读取 ARCHIVE；历史只按日期和主题检索。
```

记忆系统不会修改你的模型、权限、网络或中转配置。

## 手动自检

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\memory\check-memory.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-repo.ps1
```

- `memory\check-memory.ps1`：检查记忆库本身（大小上限、UTF-8 无 BOM、重复条目、日期格式、进行中任务数量与过期提醒、归档命名、残留 `.tmp`、误存凭据）。输出 `PASS: memory structure OK` 即通过；`WARN` 是提醒，`FAIL` 需先修复。
- `scripts\check-repo.ps1`：检查仓库本身（必需文件、所有 `.ps1` 语法、模板自检结果、密钥/本机绝对路径扫描、`VERSION` 与 `CHANGELOG.md` 一致性）。

两个脚本均零外部依赖，退出码 `0` 为通过、`1` 为失败。

## 目录约定

```text
memory/
├─ MEMORY.md              # 热层入口：进行中任务、分类索引、错误模式、用户事实
├─ RULES.md               # 写入规范（固定，不被自动化改写）
├─ check-memory.ps1       # 只读自检
├─ spaces/                # 分类记忆，按主题加载
└─ ARCHIVE/               # 冷归档，只按需检索
scripts/
└─ check-repo.ps1         # 仓库体检与脱敏扫描
hooks/
└─ pre_tool_guard.py      # 可选 PreToolUse 安全钩子
tests/
└─ test_hook.py           # 钩子行为测试（标准库 unittest）
install.ps1               # 安装与备份
```

记忆写入格式：`- YYYY-MM-DD｜事实＋边界/检查`（单条不超过 3 行）。主题事实写入对应 `spaces\*.md`；跨任务的流程教训写入 `MEMORY.md` 的错误模式；不确定归属时只在热层写一行“待归类”。

## 清理与归档原则

- 体积上限：`MEMORY.md` 不超过 10KB，单个分类文件不超过 4KB；超限时先把最旧条目归档。
- 归档命名统一为 `ARCHIVE\YYYY-MM-主题.md`，只追加、不回溯修改；日常只按日期和主题检索，禁止全量读入上下文。
- 进行中任务最多 3 条，超过 30 天未更新的条目会被自检提醒；完成即删除或移入对应分类。
- 只保留稳定、可复用的事实与错误模式；流水账、临时链接、一次性命令输出不进记忆。
- 写入前先写同目录 `.tmp` 再原子替换；中断留下的 `.tmp` 会被自检标为 `WARN`，确认无用后删除。
- 密钥、令牌、密码、私钥一律不写入记忆；自检发现疑似凭据会直接 `FAIL`。

## 跨设备迁移

1. 在旧设备上确认自检通过：`powershell -NoProfile -ExecutionPolicy Bypass -File <MEMORY_ROOT>\check-memory.ps1`。
2. 打包记忆目录（排除 `.tmp` 与 `*.bak-*`）：`Compress-Archive -Path <MEMORY_ROOT> -DestinationPath memory-backup.zip`。
3. 把压缩包拷到新设备后解压到目标目录，或直接重新运行 `install.ps1 -InstallRoot <目标目录>` 得到干净模板，再覆盖 `MEMORY.md`、`spaces\`、`ARCHIVE\`。
4. 在新设备上更新 `AGENTS.md` 中的 `<MEMORY_ROOT>` 路径，并重新运行自检确认 `PASS`。
5. 迁移包属于个人数据，不要提交到本仓库或任何公开位置。

## 可选安全钩子

`hooks\pre_tool_guard.py` 只处理两类风险：

1. 读取或复制 `.env`、私钥、凭据等敏感文件（含 `cat`、`cp`、`Get-Content`、`robocopy` 等）；
2. 强制重置、批量删除、停止进程、关机等高破坏性命令。

它不会自动修改现有 `hooks.json`。请先备份自己的配置，再按当前 Codex 版本的 Hooks 文档把脚本接入 `PreToolUse`。普通命令返回 `{"continue": true}`，事件解析失败也放行，避免钩子故障阻塞工作。行为测试：`python tests\test_hook.py`。

## 隐私与公开发布

仓库中的 `memory/` 只放模板，不要把个人版 `MEMORY.md`、分类文件、归档、密钥、日志或本机绝对路径提交到公开仓库。提交前先跑：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-repo.ps1
```

## 许可证

本项目采用 [MIT License](./LICENSE)。版本变化见 [CHANGELOG.md](./CHANGELOG.md)，主页简介与发布清单见 [docs/github-description.md](./docs/github-description.md)。
