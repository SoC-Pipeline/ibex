# Ibex RISC-V Core - Agent Context

## Project Overview

Ibex is a production-quality open source 32-bit RISC-V CPU core written in SystemVerilog, maintained by lowRISC. Originally developed as part of the PULP platform under the name "Zero-riscy", it is now actively developed for embedded control applications and has seen multiple tape-outs.

### Key Characteristics

- **Architecture**: 32-bit RISC-V processor (RV32I/E, M, C, B extensions supported)
- **Language**: SystemVerilog
- **Build System**: FuseSoC
- **License**: Apache 2.0
- **Pipeline**: 2-stage (IF/ID) or 3-stage (with optional writeback stage)
- **Verification Status**: Extensively verified with UVM testbenches, co-simulation, and formal verification

### Supported ISA Extensions

- **I**: Integer base ISA
- **E**: Embedded ISA (reduced register file)
- **M**: Integer Multiplication and Division
- **C**: Compressed instructions
- **B**: Bit Manipulation (v1.0.0 ratified + draft v0.93 sub-extensions)
- **PMP**: Physical Memory Protection

## Directory Structure

```
/home/korben/workspace/project/riscv/pulp/ibex/
├── rtl/                    # Core RTL source files (SystemVerilog)
│   ├── ibex_core.sv        # Top-level core module
│   ├── ibex_top.sv         # Top-level with tracing
│   ├── ibex_pkg.sv         # Package with constants and types
│   ├── ibex_if_stage.sv    # Instruction fetch stage
│   ├── ibex_id_stage.sv    # Instruction decode stage
│   ├── ibex_ex_block.sv    # Execution block
│   ├── ibex_wb_stage.sv    # Writeback stage (optional)
│   ├── ibex_cs_registers.sv # Control and status registers
│   ├── ibex_pmp.sv         # Physical Memory Protection
│   ├── ibex_icache.sv      # Instruction cache
│   ├── ibex_multdiv_*.sv   # Multiplier/divider implementations
│   └── ibex_register_file_*.sv # Register file variants (FF/FPGA/Latch)
├── dv/                     # Design Verification
│   ├── uvm/                # UVM testbenches
│   ├── cosim/              # Co-simulation with Spike ISS
│   ├── formal/             # Formal verification
│   ├── verilator/          # Verilator-specific testbenches
│   ├── cs_registers/       # CSR testbench
│   └── riscv_compliance/   # RISC-V compliance tests
├── doc/                    # Documentation (Sphinx/ReadTheDocs)
│   ├── 01_overview/        # High-level overview
│   ├── 02_user/            # User guide
│   ├── 03_reference/       # Reference documentation
│   └── 04_developer/       # Developer guide
├── examples/               # Example systems
│   ├── simple_system/      # Simple simulation target
│   └── sw/                 # Example software
├── vendor/                 # Vendored dependencies
│   ├── google_riscv-dv/    # RISC-V random instruction generator
│   ├── riscv-isa-sim/      # Spike ISS (for co-sim)
│   ├── lowrisc_ip/         # lowRISC IP primitives
│   └── ...
├── syn/                    # Synthesis scripts
├── util/                   # Utility scripts
└── ci/                     # CI scripts
```

## Configurations

Ibex is highly configurable via `ibex_configs.yaml`. Key supported configurations:

| Configuration | Description | Key Features |
|--------------|-------------|--------------|
| `small` | Minimal configuration | RV32IMC, 3-cycle mult, 2-stage pipeline |
| `maxperf` | Maximum performance | RV32IMC, 1-cycle mult, branch target ALU, writeback stage |
| `opentitan` | OpenTitan configuration | Full features including PMP, icache, ECC, security |
| `maxperf-pmp-bmfull` | Max perf + PMP + Bitmanip | Includes all B extensions and 16 PMP regions |

## Build System (FuseSoC)

FuseSoC is the primary build system. Core files (`.core`) define build targets.

### Key Commands

```bash
# Build Simple System simulation (default: small config)
make build-simple-system

# Build with specific configuration
fusesoc --cores-root=. run --target=sim --setup --build \
    lowrisc:ibex:ibex_simple_system \
    $(./util/ibex_config.py <config> fusesoc_opts)

# Run Simple System
make run-simple-system

# Build RISC-V compliance tests
make build-riscv-compliance

# Build CSR testbench
make build-csr-test
make run-csr-test

# Lint check
make lint-core-tracing

# Test configuration output
make test-cfg
```

### Configuration Script

The `util/ibex_config.py` script converts named configurations to FuseSoC options:

```bash
# Get FuseSoC options for a configuration
./util/ibex_config.py small fusesoc_opts
./util/ibex_config.py opentitan fusesoc_opts
./util/ibex_config.py maxperf fusesoc_opts
```

## Core RTL Architecture

### Main Modules

- **ibex_core**: Core top-level with parameterizable configuration
- **ibex_if_stage**: Instruction fetch, includes prefetch buffer and optional icache
- **ibex_id_stage**: Instruction decode and operand fetch
- **ibex_ex_block**: ALU, multiplier/divider execution
- **ibex_wb_stage**: Optional writeback stage for better performance
- **ibex_cs_registers**: Control and status registers (CSR)
- **ibex_pmp**: Physical Memory Protection unit
- **ibex_load_store_unit**: Load/store interface

### Key Parameters (ibex_core.sv)

```systemverilog
// Enable features
parameter bit          RV32E = 1'b0;           // Embedded ISA
parameter rv32m_e      RV32M = RV32MFast;      // M extension implementation
parameter rv32b_e      RV32B = RV32BNone;      // B extension implementation
parameter rv32zc_e     RV32ZC = RV32ZcaZcbZcmp; // Zc extension

// Performance features
parameter bit          BranchTargetALU = 1'b0; // Branch target ALU
parameter bit          WritebackStage = 1'b0;  // Extra pipeline stage
parameter bit          ICache = 1'b0;          // Instruction cache

// Security features
parameter bit          PMPEnable = 1'b0;       // PMP enable
parameter bit          SecureIbex = 1'b0;      // Security hardening
parameter bit          BranchPredictor = 1'b0; // Branch predictor
```

## Verification

### UVM Testbench (`dv/uvm/core_ibex/`)

- Random instruction generation using Google RISC-V DV
- Co-simulation with Spike ISS for correctness checking
- Coverage-driven verification
- Run with: `cd dv/uvm/core_ibex && make ...`

### Co-simulation (`dv/cosim/`)

- DPI-based interface to Spike RISC-V ISA Simulator
- Checks architectural state against golden reference
- Used in UVM testbench and other verification environments

### Formal Verification (`formal/`)

- Data-independent timing properties
- ICache formal checks

### CSR Testbench (`dv/cs_registers/`)

- Dedicated testbench for control/status registers
- Exhaustive testing of CSR behaviors

## Simple System Example

Located in `examples/simple_system/`, provides an easy way to run bare-metal code:

### Components
- Ibex core
- Single unified memory (1 MB @ 0x100000)
- ASCII output peripheral (0x20000)
- Simulation halt register (0x20008)
- RISC-V timer (0x30000-0x3000C)

### Build Software
```bash
cd examples/sw/simple_system/hello_test
make
```

### Run Simulation
```bash
# Build
make build-simple-system

# Run with software
./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
    --raminit=examples/sw/simple_system/hello_test/hello_test.elf
```

## Development Guidelines

### Coding Style

- **SystemVerilog**: Follow [lowRISC Verilog Coding Style](https://github.com/lowRISC/style-guides/blob/master/VerilogCodingStyle.md)
- **C/C++**: Follow [OpenTitan C++ Style Guide](https://opentitan.org/book/doc/contributing/style_guides/c_cpp_coding_style.html)
- Use `clang-format` for C/C++ code

### Git Commit Messages

- Limit subject line to 50 characters
- Capitalize subject line
- Use imperative mood ("Add feature" not "Added feature")
- Separate subject from body with blank line
- Wrap body at 72 characters

### Contribution Workflow

1. Create a feature branch
2. Make focused commits (one logical change per commit)
3. Write meaningful commit messages
4. Open Pull Request
5. Address review feedback (fixup commits, rebase for clean history)

## Key File References

| File | Purpose |
|------|---------|
| `rtl/ibex_pkg.sv` | Package with all constants, types, enums |
| `rtl/ibex_core.sv` | Core top-level module |
| `rtl/ibex_top.sv` | Top-level with tracing interface |
| `ibex_configs.yaml` | Named configuration definitions |
| `src_files.yml` | Legacy file list for some tools |
| `Makefile` | Common build shortcuts |
| `python-requirements.txt` | Python dependencies |
| `util/ibex_config.py` | Configuration utility |

## Documentation

Full documentation is available at [ibex-core.readthedocs.io](https://ibex-core.readthedocs.io/en/latest/).

Local documentation is in `doc/` directory:
- `doc/01_overview/`: High-level overview and compliance
- `doc/02_user/`: User guide for integration
- `doc/03_reference/`: Detailed reference (pipeline, CSRs, verification, etc.)
- `doc/04_developer/`: Developer guide

## Common Tasks

### Run with Different Configurations
```bash
# Run with opentitan config
IBEX_CONFIG=opentitan make build-simple-system

# Or use fusesoc directly
fusesoc --cores-root=. run --target=sim --setup --build \
    lowrisc:ibex:ibex_simple_system \
    $(./util/ibex_config.py opentitan fusesoc_opts)
```

### Generate Traces
```bash
# Build with tracing enabled (default)
# Run with -t flag
./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
    -t --raminit=<program.elf>
# Generates: trace_core_00000000.log, ibex_simple_system.fst
```

### Python Dependencies
```bash
pip3 install -r python-requirements.txt
```

## External Resources

- **Repository**: https://github.com/lowRISC/ibex
- **Documentation**: https://ibex-core.readthedocs.io/
- **Issue Tracker**: https://github.com/lowRISC/ibex/issues
- **Zulip Chat**: https://lowrisc.zulipchat.com/#narrow/stream/198227-ibex
- **Demo System**: https://github.com/lowrisc/ibex-demo-system
