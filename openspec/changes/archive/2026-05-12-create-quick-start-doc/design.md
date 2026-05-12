## Context

Ibex 项目已有完善的文档结构（`doc/` 目录使用 Sphinx/ReadTheDocs），但新用户需要一份集中的快速入门指南。现有文档分散在多个章节：`getting_started.rst`、`examples.rst`、`system_requirements.rst` 等。本设计旨在创建一份统一的 `quick-start.md` 文档，整合所有必要信息。

## Goals / Non-Goals

**Goals:**
- 创建一份完整的快速入门文档，覆盖从环境搭建到获取 PPA 报告的完整流程
- 使用 Python venv 进行依赖管理（而非系统 Python）
- 明确标注工具版本要求和已知问题
- 提供清晰的配置系统使用说明
- 包含故障排除部分

**Non-Goals:**
- 不替代现有详细文档，仅作为入口点
- 不深入讲解 RTL 设计细节
- 不涵盖 UVM 验证环境的完整搭建（仅提及）

## Decisions

### 1. 文档格式：Markdown vs reStructuredText
**Decision:** 使用 Markdown 格式
**Rationale:** 
- 虽然项目文档使用 Sphinx（reStructuredText），但 Markdown 更易读且与 GitHub 兼容
- 可以在 `index.rst` 中使用 `.. mdinclude::` 或转换为 rst 包含
- 用户更熟悉 Markdown

### 2. Python 环境管理：venv vs conda vs pipenv
**Decision:** 使用标准库 `venv`
**Rationale:**
- `venv` 是 Python 3 标准库，无需额外安装
- 比 conda 更轻量
- 比 pipenv 更简单直接
- 命令简单：`python3 -m venv .venv`

### 3. 工具版本说明详细程度
**Decision:** 提供版本要求和已知问题摘要，详细信息链接到官方文档
**Rationale:**
- Verilator 需要特定版本，包管理器版本通常太旧
- 需要提及 Spike、RISC-V toolchain 等工具
- 避免重复维护版本信息（链接到 `check_tool_requirements.core`）

### 4. 配置系统展示方式
**Decision:** 使用表格展示配置差异，提供具体命令示例
**Rationale:**
- 配置选项多（RV32E/M/B、ICache、PMP 等）
- 用户需要快速了解 `small` vs `opentitan` 的差异
- 具体命令可复制粘贴

### 5. PPA 流程详细程度
**Decision:** 提供完整流程，但注明这是"实验性"流程
**Rationale:**
- 综合流程在 `syn/README.md` 已有详细说明
- 但新用户需要快速了解如何获取面积/时序报告
- 需要说明 Nangate45 库的路径设置

## Risks / Trade-offs

| Risk | Mitigation |
|------|------------|
| 文档与代码不同步 | 在文档顶部添加最后更新日期；定期 review |
| 工具版本要求变化 | 链接到官方 tool_requirements 文件，不硬编码版本号 |
| 路径假设（如 Nangate45）不适用于所有用户 | 明确标注为示例路径，用户需根据实际情况调整 |
| 文档过长失去"quick"的意义 | 使用折叠章节（details/summary）或分节清晰 |

## Migration Plan

1. 创建 `doc/02_user/quick-start.md` 文件
2. 更新 `doc/02_user/index.rst` 添加新文档链接
3. 本地构建文档验证：`cd doc && make html`
4. 提交 PR 审核

## Open Questions

1. 是否需要包含 FPGA 流程（Xilinx Vivado）的快速入门？
2. 协同仿真（cosim）流程是否太复杂，应该放在进阶文档？
3. 是否需要提供 Docker 镜像作为一键环境？
