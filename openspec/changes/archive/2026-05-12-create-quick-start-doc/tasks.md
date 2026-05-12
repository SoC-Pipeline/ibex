## 1. 文档结构与基础内容

- [x] 1.1 创建 `doc/02_user/quick-start.md` 文件
- [x] 1.2 添加文档标题和简介部分
- [x] 1.3 创建目录结构（Table of Contents）

## 2. 环境准备章节

- [x] 2.1 编写 Python venv 创建和激活说明
- [x] 2.2 添加 Python 依赖安装命令 (`pip install -r python-requirements.txt`)
- [x] 2.3 列出系统依赖（libelf-dev, srecord）
- [x] 2.4 添加 RISC-V 工具链获取链接和说明

## 3. 工具版本要求

- [x] 3.1 添加 Verilator 版本要求和源码编译建议
- [x] 3.2 列出支持的仿真器（Verilator, VCS, Xcelium, Questa）
- [x] 3.3 添加已知问题说明（Yosys、Quartus 不支持）
- [x] 3.4 添加可选工具说明（sv2v, Yosys, OpenSTA 用于综合）

## 4. Simple System 仿真指南

- [x] 4.1 编写 `make build-simple-system` 构建说明
- [x] 4.2 添加软件编译步骤（hello_test）
- [x] 4.3 编写运行仿真命令及参数说明（--raminit, -t）
- [x] 4.4 说明输出文件（.log, .csv, trace 文件）

## 5. 配置系统说明

- [x] 5.1 创建配置对比表格（small, maxperf, opentitan）
- [x] 5.2 添加使用特定配置的命令示例
- [x] 5.3 说明 `ibex_config.py` 工具的用法

## 6. PPA 报告获取

- [x] 6.1 编写综合环境设置步骤（syn_setup.sh）
- [x] 6.2 添加 Nangate45 库获取链接
- [x] 6.3 说明 `syn_yosys.sh` 执行流程
- [x] 6.4 解释输出报告（area.rpt, timing/*.rpt）

## 7. 故障排除

- [x] 7.1 添加常见问题：Verilator 版本过旧
- [x] 7.2 添加常见问题：找不到 RISC-V 工具链
- [x] 7.3 添加常见问题：综合流程依赖缺失

## 8. 文档集成

- [x] 8.1 更新 `doc/02_user/index.rst` 添加 quick-start.md 链接
- [x] 8.2 验证文档构建（`cd doc && make html`）
- [x] 8.3 检查所有内部链接有效性

## 9. 审查与完成

- [x] 9.1 自我审查文档完整性和准确性
- [x] 9.2 运行拼写检查
- [x] 9.3 确保代码块格式正确
