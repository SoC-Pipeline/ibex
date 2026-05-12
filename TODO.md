# TODO

1. 理解仓库，理解文档
1. 理解梳理的流程: doc/02_user/quick-start.rst

## 需求： 整理脚本

1. 仿真冒烟测试
  - 将 verilator 仿真执行起来，debug它
  - 整理出一个case执行脚本
  - pip 使用 venv 创建 .venv 目录来维护环境
  - 注意调试通过
  - 命令整理到 build.sh 中，默认输出help，build.sh sim 执行冒烟测试

1. 其他流程相关的冒烟测试
  ./build.sh lint
  ./build.sh synth
  ./build.sh sta
  ./build.sh clean -> 清理临时文件

## 环境

1. 加载环境工具

module load riscv-toolchain/master-v20251230
module load openEDA/sv2v
module load openEDA/yosys/v0.64
module load openEDA/openSTA/master
module load openEDA/verilator/v5.010

1. pip 包相关使用 venv:

```
python3 -m venv .venv
source .venv/bin/activate
```
