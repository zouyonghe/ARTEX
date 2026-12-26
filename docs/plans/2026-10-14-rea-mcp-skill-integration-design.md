# REA MCP 与 Skill 接入设计

## 目标

让 ARTEX Agent 能使用当前 REA 的逆向分析能力，同时继续复用 ARTEX
现有 MCP、Skill、可见性、审批和工具调用记录机制。

## 范围

- 在 ARTEX 中幂等创建名为 `rea` 的 stdio MCP 配置。
- 使用固定版本 `rea-agents@6.4.0`，避免 `latest` 漂移。
- 将 REA 的 `reverse-engineer-anything` Skill 安装到 ARTEX 的 `skills/`
  目录，并声明其依赖 `rea` MCP。
- 保留用户已有的同名 MCP 配置，不覆盖命令、参数、环境变量或启用状态。
- 增加配置幂等性和 Skill 存在性验证。

## 非目标

- 不把 REA Node.js 运行时或原生分析器打包进 ARTEX。
- 不自动安装 Node.js、npm、Hopper、Ghidra、IDA、JADX 等外部依赖。
- 不替用户配置 native provider，也不执行真实目标逆向分析。
- 不改变 ARTEX 已有 MCP 审批、可见性和输出记录语义。

## 架构与数据流

```text
ARTEX Agent
  -> reverse-engineer-anything Skill
  -> visible `rea` MCP server
  -> npx -y rea-agents@6.4.0 mcp
  -> REA tools and Evidence
  -> ARTEX tool capture / approval / output persistence
```

ARTEX 通过现有 `stdio` MCP 客户端连接 REA。启动发现流程缓存 REA 工具名称；
实际调用仍由现有 MCP 生命周期和 Agent 可见性控制处理。

## 配置策略

在数据库初始化或默认配置迁移处增加幂等种子：

```json
{
  "name": "rea",
  "transport": "stdio",
  "command": "npx",
  "args": ["-y", "rea-agents@6.4.0", "mcp"],
  "env": {},
  "enabled": true
}
```

只按名称判断是否已存在。已存在时不修改用户配置；不存在时插入默认配置。
ARTEX 启动时发现工具失败只记录诊断，不阻塞主服务启动。

## Skill 策略

从当前 REA 源码同步完整的 `reverse-engineer-anything` Skill 到 ARTEX 的
`skills/reverse-engineer-anything/`。保持其说明和引用文件，不复制 REA 的
构建产物。Skill 元数据增加或保留：

```yaml
mcps:
  - rea
```

Skill 文件属于 ARTEX 的可管理 Skill 资源，继续由现有 Skill API 和 Agent
可见性规则管理。

## 错误处理与安全

- 不覆盖已有 MCP 配置，避免破坏用户凭据和自定义参数。
- 不把凭据放进 `npx` 参数；MCP 环境变量保持为空。
- `npx`、Node.js 或网络不可用时，ARTEX 仍可启动；REA MCP 显示发现失败。
- 固定 npm 版本降低供应链漂移；后续升级通过明确版本变更完成。
- 不提交密钥、`.env`、构建产物或本地运行状态。

## 验证

1. 单元测试验证默认 REA 配置只插入一次。
2. 单元测试验证已有 `rea` 配置完全保留。
3. 验证 Skill 的 `SKILL.md`、引用文件和 `mcps: [rea]` 元数据存在。
4. 在具备 Node.js/npm 的环境执行 MCP discovery，确认 REA 工具可缓存。
5. 执行 ARTEX 相关 Go 测试和构建检查。
