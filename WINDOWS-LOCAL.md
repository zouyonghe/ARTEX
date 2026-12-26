# Windows 本机部署

本仓库支持在 Windows 上构建内嵌前端的 `artex.exe`。本机部署使用项目内的独立 PostgreSQL，不需要 Docker。

## 前置条件与目录

- Node.js 22 或更新受支持版本、npm、Git，以及 `go.mod` 要求的 Go 工具链（可由 `GOTOOLCHAIN=auto` 自动下载）。
- 从 PostgreSQL 官方 Windows 下载页进入 EDB binaries，下载 Windows x64 ZIP 并核对官方 SHA256。解压后 `pg_ctl.exe` 位于 `.runtime/postgresql/pgsql/bin/`。
- 使用 `initdb` 创建 `.runtime/postgres-data`，仅监听 `127.0.0.1:5433`，使用 SCRAM 密码认证。创建独立的 `artex` 角色与数据库；不要让应用使用数据库超级用户。
- 按 `config.example.json` 创建 `config.json`，填入本机数据库信息，`skill_dir` 指向本仓库的 `skills`。配置与密码禁止提交。
- `.runtime` 保存 PostgreSQL 程序、数据库文件、日志和进程信息；`data` 保存 ARTEX 任务数据。数据库文件不能放入可浏览的任务工作区。

## 构建与启停

在仓库目录运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-windows.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\start-local.ps1
```

构建脚本会安装锁文件对应的前端依赖、运行前端测试、静态导出，再编译内嵌页面的 Go 程序。已有依赖时可以传 `-SkipInstall`。
运行中可传 `-OutputPath .runtime/artex-next.exe` 暂存新版，确认构建成功后再停机替换根目录的 `artex.exe`。
本地版本标记为 `dev-<commit>`，页面更新功能不会用公开发行包覆盖本分支改进。

打开 `http://127.0.0.1:8787/setup/` 设置管理员密码，然后在页面配置 LLM。服务仅监听本机，默认不添加开机自启或防火墙规则。
日志位于 `.runtime/logs/artex.stdout.log`、`.runtime/logs/artex.stderr.log`、`.runtime/logs/postgres.log`。

停止前请先在页面停止运行中的任务：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\start-local.ps1 -Stop
```

此命令结束本项目守护进程和子进程，再用 PostgreSQL `fast` 模式正常关闭数据库。停止命令会中断活动任务。
重新构建前应停止应用；更新前备份 `config.json`、`jwt.key`、`data` 与数据库（使用 `pg_dump`，或数据库关闭后的文件备份）。

## 验证

`/api/health` 应返回 `ok: true`，`/api/auth/status` 首次部署应返回 `initialized: false`，`/setup/` 应显示真实初始化页面。
后端集成测试必须使用另建的可丢弃数据库，并通过 `ARTEX_TEST_PG_DSN` 显式传入；不要使用运行数据库。
根模块使用 `go test -p 1 ./...`；嵌套的 `norma` 模块需要单独验证，根模块命令不会覆盖它。

## 2026-11-13 更新范围

GitHub 登记的 `mhtsec/ARTEX` 上游及原 `Autumn-27/ARTEX` 均返回 404，无法验证其最新提交。此前 PR #15 已采用过 `RC-CHN/ARTEX` 的定向修复，因此本次继续从该社区分支选择兼容修复，并记录来源：

- `05a861856c69ddbbf4b904680ea984ca2757519f`：流中断时不执行未完成的工具输入，保留已执行工具结果，避免错误重放。适配本仓库模块路径和查询生命周期。
- `e958515d98542b7e3f98e9ab953d448380d0b485`：已结束轮次中没有结果的工具显示结束状态，不再一直显示“执行中”，也不推断执行成功。

保留本分支的 REA、MCP 来源和重定向校验、JWT 原子密钥处理、凭据脱敏、前端错误反馈以及固定 pacing 行为。未整体合并社区分支的 runner、预算和资源库重构。

## 本地 REA 连接

本机 `E:/Git/rea` 构建的 REA 6.9.0 使用项目内 Node 24.22.1。ARTEX 的 `rea` MCP 配置为独立 stdio 进程：
新安装的默认种子固定 `rea-agents@6.9.0`，需要 REA 指定的 Node 24.22.1 或兼容版本；已有用户编辑的 MCP 配置不会被种子覆盖。

```json
{
  "transport": "stdio",
  "command": "E:/Git/rea/.runtime/node/node-v24.22.1-win-x64/node.exe",
  "args": ["E:/Git/rea/scripts/rea.mjs", "mcp"],
  "env": {
    "REA_MCP_INPUT_SCHEMA_PROFILE": "compact",
    "REA_MCP_OUTPUT_SCHEMA_PROFILE": "compact",
    "GHIDRA_INSTALL_DIR": "E:/Git/rea/.runtime/ghidra/ghidra_12.1.4_PUBLIC",
    "JAVA_HOME": "E:/Git/rea/.runtime/jdk/jdk-21.0.13+9"
  }
}
```

实际配置持久化在本机数据库，可在「系统 / MCP」查看。连接验证发现 255 个工具。
配套 `reverse-engineer-anything` 技能同步自同版本源码并保留 ARTEX 的 `mcps: [rea]`。
OpenCode 与 Codex 也应各自启动 stdio 进程；不要让多个客户端共用 REA 单会话 HTTP 服务。
注册完成后需开启新的客户端会话以加载工具和技能。
本机同时安装并验证了 Ghidra 12.1.4 与 JDK 21.0.13，深度原生分析无需商业 IDA 许可。
