## Why

Ibex 项目目前缺少一份简洁的入门文档，新用户难以快速了解如何构建仿真环境、运行测试和获取 PPA 报告。虽然项目有详细的文档，但分散在不同章节，缺少一份集中的快速开始指南。创建 quick-start.md 文档可以降低新用户的入门门槛，帮助他们快速上手。

## What Changes

- 创建 `doc/02_user/quick-start.md` 文档，包含：
  - 环境准备（Python venv、工具依赖）
  - Simple System 快速仿真指南
  - 配置系统说明
  - PPA 报告获取流程
  - 工具版本要求与注意事项

## Capabilities

### New Capabilities
- `quick-start-doc`: 快速入门文档，指导新用户完成环境搭建、仿真运行和结果分析

### Modified Capabilities
- （无现有 spec 需要修改）

## Impact

- 新增文档文件 `doc/02_user/quick-start.md`
- 可能需要更新 `doc/02_user/index.rst` 添加新文档链接
- 不影响现有代码和 RTL
