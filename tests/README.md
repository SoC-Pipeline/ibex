# Ibex Test Scripts

This directory contains test scripts for the Ibex RISC-V core, designed to work with Verilator simulation.

## Overview

Three main scripts are provided:

- `setup_env.sh` - Environment setup (loads modules, activates venv)
- `smoke_test.sh` - Quick sanity checks (5 tests)
- `regression_test.sh` - Full regression testing (multiple configs x tests)

## Prerequisites

The test scripts assume you have:

1. **Module system** - For loading tools (like environment modules)
2. **Verilator** - Available via `module load openEDA/verilator/v5.010`
3. **RISC-V Toolchain** - Available via `module load riscv-toolchain/master-v20251230`
4. **Python 3.10+** - With virtual environment support

If you don't use modules, ensure the tools are in your PATH.

## Quick Start

```bash
# 1. Setup environment (run once per shell session)
source tests/setup_env.sh

# 2. Run smoke tests
./tests/smoke_test.sh

# 3. Run full regression
./tests/regression_test.sh
```

## Scripts

### setup_env.sh

Sets up the test environment by:
- Loading required modules (Verilator, RISC-V toolchain)
- Creating/activating Python virtual environment (`.venv`)
- Installing Python dependencies

**Usage:**
```bash
source tests/setup_env.sh [verilator_version]
```

**Examples:**
```bash
# Use default Verilator version (v5.010)
source tests/setup_env.sh

# Use specific Verilator version
source tests/setup_env.sh v5.044
```

**Available Verilator versions:** (check your module system)
- v5.010 (default)
- v5.044
- v5.046

### smoke_test.sh

Runs quick sanity checks to verify basic functionality:

1. Environment check (tools in PATH)
2. Simulator build
3. Test software build
4. Simulation execution
5. Output file verification

**Usage:**
```bash
./tests/smoke_test.sh [OPTIONS]
```

**Options:**
| Option | Description |
|--------|-------------|
| `-h, --help` | Show help message |
| `-c, --config` | Ibex configuration (default: small) |
| `-s, --skip-build` | Skip simulator build (use existing) |
| `-v, --verbose` | Show verbose build output |
| `--list` | List available tests |

**Examples:**
```bash
# Run smoke tests with default config
./tests/smoke_test.sh

# Test with opentitan configuration
./tests/smoke_test.sh -c opentitan

# Skip build (faster if already built)
./tests/smoke_test.sh -s

# Verbose output for debugging
./tests/smoke_test.sh -v
```

**Output:**
- Results saved to: `tests/results/smoke/`
- Files: build logs, simulation logs, trace files

### regression_test.sh

Runs comprehensive regression tests across multiple configurations and test cases.

**Default test matrix:**
- Configurations: small, maxperf, opentitan
- Test cases: hello_test, dummy_instr_test, pmp_smoke_test

**Usage:**
```bash
./tests/regression_test.sh [OPTIONS]
```

**Options:**
| Option | Description |
|--------|-------------|
| `-h, --help` | Show help message |
| `-c, --configs` | Configs to test (comma-separated) |
| `-t, --tests` | Test cases to run (comma-separated) |
| `-j, --jobs` | Parallel jobs (default: 1) |
| `-s, --skip-build` | Skip building simulators |
| `-v, --verbose` | Verbose output |
| `-q, --quick` | Quick mode (hello_test + small only) |
| `--list` | List available configs and tests |
| `--smoke-only` | Run smoke test only |

**Examples:**
```bash
# Full regression (all configs, all tests)
./tests/regression_test.sh

# Quick mode (fastest)
./tests/regression_test.sh -q

# Specific configurations
./tests/regression_test.sh -c small,maxperf

# Specific test cases
./tests/regression_test.sh -t hello_test

# Parallel execution (4 jobs)
./tests/regression_test.sh -j 4

# List available options
./tests/regression_test.sh --list
```

**Output:**
- Results saved to: `tests/results/regression_YYYYMMDD_HHMMSS/`
- Directory structure: `<config>/<test_case>/`
- Summary file: `summary.txt`

## Test Cases

Test cases are located in `examples/sw/simple_system/`:

| Test Case | Description |
|-----------|-------------|
| `hello_test` | Basic hello world, prints simulation statistics |
| `dummy_instr_test` | Tests dummy instruction insertion (security feature) |
| `pmp_smoke_test` | Tests Physical Memory Protection |

## Ibex Configurations

Available configurations (defined in `ibex_configs.yaml`):

| Configuration | Description |
|---------------|-------------|
| `small` | Minimal config (RV32IMC, 3-cycle mult) |
| `maxperf` | Maximum performance (1-cycle mult, writeback stage) |
| `opentitan` | OpenTitan config (full features, PMP, icache, ECC) |
| `maxperf-pmp-bmfull` | Max perf + PMP + all B extensions |

## Results Directory Structure

```
tests/results/
├── smoke/                          # Smoke test results
│   ├── build.log
│   ├── sw_build.log
│   ├── simulation.log
│   ├── ibex_simple_system.log
│   ├── ibex_simple_system_pcount.csv
│   └── trace_core_00000000.log
└── regression_YYYYMMDD_HHMMSS/     # Regression test results
    ├── build_<config>.log          # Build logs per config
    ├── summary.txt                 # Test summary
    ├── small/
    │   ├── hello_test/
    │   │   ├── build.log
    │   │   ├── simulation.log
    │   │   └── ...
    │   └── dummy_instr_test/
    └── opentitan/
        └── ...
```

## Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `IBEX_CONFIG` | Default configuration | small |
| `PARALLEL_JOBS` | Number of parallel jobs | 1 |
| `IBEX_ROOT` | Ibex repository root | auto-detected |

## CI/CD Integration

These scripts can be used in CI pipelines:

```yaml
# Example GitHub Actions
steps:
  - uses: actions/checkout@v3
  
  - name: Setup Environment
    run: source tests/setup_env.sh
    
  - name: Run Smoke Tests
    run: ./tests/smoke_test.sh
    
  - name: Run Regression Tests
    run: ./tests/regression_test.sh -q
    
  - name: Upload Results
    uses: actions/upload-artifact@v3
    with:
      name: test-results
      path: tests/results/
```

## Troubleshooting

### Module command not found

If you don't use environment modules, manually add tools to PATH:
```bash
export PATH=/path/to/verilator/bin:$PATH
export PATH=/path/to/riscv-toolchain/bin:$PATH
source tests/setup_env.sh
```

### Build failures

Check build logs in results directory:
```bash
cat tests/results/smoke/build.log
```

### Simulation timeouts

Some tests may timeout (exit code 124). This is often expected behavior for tests that don't self-terminate. The scripts handle this appropriately.

### Permission denied

Ensure scripts are executable:
```bash
chmod +x tests/*.sh
```

## Tips

1. **First run**: Use `smoke_test.sh` to verify your environment
2. **Development**: Use `-s` to skip rebuilds during iteration
3. **Debugging**: Use `-v` for verbose output
4. **Quick check**: Use `-q` or `--smoke-only` for fastest feedback
5. **Parallel builds**: Use `-j N` for faster regression testing

## See Also

- [Simple System README](../examples/simple_system/README.md)
- [Ibex Documentation](https://ibex-core.readthedocs.io/)
- [Quick Start Guide](../doc/02_user/quick-start.rst)
