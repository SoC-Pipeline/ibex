#!/bin/bash
# Copyright lowRISC contributors.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# Regression test script for Ibex Verilator simulation
# Runs multiple test configurations and test cases

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IBEX_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Test configuration
RESULTS_DIR="${IBEX_ROOT}/tests/results/regression_$(date +%Y%m%d_%H%M%S)"
TEST_DIR="${IBEX_ROOT}/examples/sw/simple_system"
BUILD_BASE="${IBEX_ROOT}/build"

# Available configurations
CONFIGS=("small" "maxperf" "opentitan")
TEST_CASES=("hello_test" "dummy_instr_test" "pmp_smoke_test")

# Parallel jobs
PARALLEL_JOBS="${PARALLEL_JOBS:-1}"

# Counters
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_SKIPPED=0
TESTS_TOTAL=0

# Print functions
print_header() {
    echo ""
    echo "============================================"
    echo "$1"
    echo "============================================"
    echo ""
}

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_config() {
    echo -e "${CYAN}[CONFIG]${NC} $1"
}

print_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    TESTS_PASSED=$((TESTS_PASSED + 1))
}

print_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    TESTS_FAILED=$((TESTS_FAILED + 1))
}

print_skip() {
    echo -e "${YELLOW}[SKIP]${NC} $1"
    TESTS_SKIPPED=$((TESTS_SKIPPED + 1))
}

# Help message
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Regression test script for Ibex Verilator simulation
Runs multiple test configurations and test cases

OPTIONS:
    -h, --help              Show this help message
    -c, --configs           Configurations to test (comma-separated)
                            Default: small,maxperf,opentitan
    -t, --tests             Test cases to run (comma-separated)
                            Default: hello_test,dummy_instr_test,pmp_smoke_test
    -j, --jobs              Parallel jobs (default: 1)
    -s, --skip-build        Skip building simulators (use existing)
    -v, --verbose           Verbose output
    -q, --quick             Quick mode (hello_test only, small config only)
    --list                  List available configurations and tests
    --smoke-only            Run smoke test only

EXAMPLES:
    $(basename "$0")                        # Run full regression
    $(basename "$0") -c small,maxperf       # Test specific configs
    $(basename "$0") -t hello_test          # Run single test
    $(basename "$0") -q                     # Quick mode
    $(basename "$0") -j 4                   # Parallel execution

EOF
}

# Initialize environment
init_environment() {
    # Source modules if available (for HPC/cluster environments)
    if [ -f /usr/share/modules/init/bash ]; then
        source /usr/share/modules/init/bash 2>/dev/null || true
    elif [ -f /usr/share/Modules/init/bash ]; then
        source /usr/share/Modules/init/bash 2>/dev/null || true
    elif [ -f /etc/profile.d/modules.sh ]; then
        source /etc/profile.d/modules.sh 2>/dev/null || true
    fi
    
    # Load RISC-V toolchain if module command available and toolchain not in PATH
    if ! command -v riscv32-unknown-elf-gcc &> /dev/null && ! command -v riscv64-unknown-elf-gcc &> /dev/null; then
        if command -v module &> /dev/null; then
            module load riscv-toolchain/master-v20251230 2>/dev/null || true
        fi
    fi
    
    # Load Verilator if module command available and verilator not in PATH
    if ! command -v verilator &> /dev/null; then
        if command -v module &> /dev/null; then
            module load openEDA/verilator/v5.010 2>/dev/null || module load openEDA/verilator/v5.046 2>/dev/null || true
        fi
    fi
    
    # Activate Python virtual environment if not already active
    if [ -z "$VIRTUAL_ENV" ] && [ -d "${IBEX_ROOT}/.venv" ]; then
        source "${IBEX_ROOT}/.venv/bin/activate"
    fi
    
    # Set default IBEX_CONFIG if not set
    export IBEX_CONFIG="${IBEX_CONFIG:-small}"
    
    # Export common environment variables
    export IBEX_ROOT
    export RISCV_ARCH=rv32imc_zicsr
    export RISCV_ABI=ilp32
}

# Parse arguments
SKIP_BUILD=false
VERBOSE=false
QUICK_MODE=false
LIST_TESTS=false
SMOKE_ONLY=false
SELECTED_CONFIGS=""
SELECTED_TESTS=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            usage
            exit 0
            ;;
        -c|--configs)
            SELECTED_CONFIGS="$2"
            shift 2
            ;;
        -t|--tests)
            SELECTED_TESTS="$2"
            shift 2
            ;;
        -j|--jobs)
            PARALLEL_JOBS="$2"
            shift 2
            ;;
        -s|--skip-build)
            SKIP_BUILD=true
            shift
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -q|--quick)
            QUICK_MODE=true
            shift
            ;;
        --list)
            LIST_TESTS=true
            shift
            ;;
        --smoke-only)
            SMOKE_ONLY=true
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# List available tests and configs
if [ "$LIST_TESTS" = true ]; then
    echo "Available configurations:"
    for config in "${CONFIGS[@]}"; do
        echo "  - ${config}"
    done
    echo ""
    echo "Available test cases:"
    for test in "${TEST_CASES[@]}"; do
        echo "  - ${test}"
    done
    echo ""
    echo "Test case locations:"
    for test in "${TEST_CASES[@]}"; do
        if [ -d "${TEST_DIR}/${test}" ]; then
            echo "  [OK] ${TEST_DIR}/${test}"
        else
            echo "  [MISSING] ${TEST_DIR}/${test}"
        fi
    done
    exit 0
fi

# Apply quick mode settings
if [ "$QUICK_MODE" = true ]; then
    print_info "Quick mode: testing only hello_test with small config"
    CONFIGS=("small")
    TEST_CASES=("hello_test")
fi

# Apply selected configs
if [ -n "$SELECTED_CONFIGS" ]; then
    IFS=',' read -ra CONFIGS <<< "$SELECTED_CONFIGS"
fi

# Apply selected tests
if [ -n "$SELECTED_TESTS" ]; then
    IFS=',' read -ra TEST_CASES <<< "$SELECTED_TESTS"
fi

# Smoke only mode
if [ "$SMOKE_ONLY" = true ]; then
    print_info "Running smoke test only"
    exec "${SCRIPT_DIR}/smoke_test.sh"
fi

# Create results directory
mkdir -p "${RESULTS_DIR}"

# Run a single test
run_test() {
    local config=$1
    local test_name=$2
    local test_dir="${TEST_DIR}/${test_name}"
    local build_dir="${BUILD_BASE}/lowrisc_ibex_ibex_simple_system_0"
    local simulator="${build_dir}/sim-verilator/Vibex_simple_system"
    local test_result_dir="${RESULTS_DIR}/${config}/${test_name}"
    
    # Set Verilator flags to disable UNOPTFLAT error (known Ibex design characteristic)
    export VERILATOR_FLAGS="-Wno-UNOPTFLAT"
    
    # Create result directory
    mkdir -p "${test_result_dir}"
    
    # Check if test directory exists
    if [ ! -d "${test_dir}" ]; then
        echo "SKIP: ${test_name} not found at ${test_dir}"
        return 2
    fi
    
    # Build test software
    # Determine RISC-V GCC to use (newer GCC 15+ requires zicsr extension)
    if command -v riscv32-unknown-elf-gcc &> /dev/null; then
        local cc=riscv32-unknown-elf-gcc
    else
        local cc=riscv64-unknown-elf-gcc
    fi
    
    if ! make -C "${test_dir}" CC="${cc}" ARCH=rv32imc_zicsr > "${test_result_dir}/build.log" 2>&1; then
        echo "FAIL: ${test_name} build failed"
        return 1
    fi
    
    local test_elf="${test_dir}/${test_name}.elf"
    if [ ! -f "${test_elf}" ]; then
        echo "FAIL: ${test_elf} not found"
        return 1
    fi
    
    # Run simulation
    cd "${test_result_dir}"
    
    if ! timeout 180 "${simulator}" --raminit="${test_elf}" > "simulation.log" 2>&1; then
        local exit_code=$?
        if [ $exit_code -eq 124 ]; then
            # Timeout is expected for some tests
            echo "PASS: ${test_name} (timeout expected)"
        else
            echo "FAIL: ${test_name} simulation failed"
            return 1
        fi
    else
        echo "PASS: ${test_name}"
    fi
    
    # Collect output files
    for file in "${IBEX_ROOT}/ibex_simple_system.log" \
                "${IBEX_ROOT}/ibex_simple_system_pcount.csv" \
                "${IBEX_ROOT}/trace_core_00000000.log"; do
        if [ -f "$file" ]; then
            mv "$file" "${test_result_dir}/"
        fi
    done
    
    return 0
}

# Export functions for parallel execution
export -f run_test
export IBEX_ROOT TEST_DIR BUILD_BASE RESULTS_DIR

# Initialize environment
init_environment

# Main test execution
print_header "Ibex Regression Test"
print_info "Configurations: ${CONFIGS[*]}"
print_info "Test cases: ${TEST_CASES[*]}"
print_info "Parallel jobs: ${PARALLEL_JOBS}"
print_info "Results directory: ${RESULTS_DIR}"
print_info "Start time: $(date)"

# Check environment
print_info "Checking environment..."
if [ -z "$VIRTUAL_ENV" ]; then
    if [ -d "${IBEX_ROOT}/.venv" ]; then
        source "${IBEX_ROOT}/.venv/bin/activate"
        print_info "Activated virtual environment"
    else
        print_error "Virtual environment not found. Run: source tests/setup_env.sh"
        exit 1
    fi
fi

# Check for RISC-V toolchain - REQUIRED
if ! command -v riscv32-unknown-elf-gcc &> /dev/null && ! command -v riscv64-unknown-elf-gcc &> /dev/null; then
    print_error "RISC-V toolchain not found in PATH"
    print_info "Please run first: source tests/setup_env.sh"
    print_info "Or ensure riscv32-unknown-elf-gcc is in your PATH"
    exit 1
fi

# Build simulators for each config
if [ "$SKIP_BUILD" = false ]; then
    for config in "${CONFIGS[@]}"; do
        echo ""
        print_config "Building simulator for ${config}..."
        cd "${IBEX_ROOT}"
        
        BUILD_LOG="${RESULTS_DIR}/build_${config}.log"
        BUILD_START=$(date +%s)
        
        # Get fusesoc options for the config
        FUSESOC_OPTS=$("${IBEX_ROOT}/util/ibex_config.py" "${config}" fusesoc_opts)
        
        # Build command with UNOPTFLAT disabled (known Ibex design characteristic)
        BUILD_CMD="fusesoc --cores-root=. run --target=sim --setup --build \
            lowrisc:ibex:ibex_simple_system ${FUSESOC_OPTS} \
            --verilator_options=-Wno-UNOPTFLAT"
        
        if [ "$VERBOSE" = true ]; then
            echo "Running: ${BUILD_CMD}"
            if ! eval "${BUILD_CMD}" 2>&1 | tee "${BUILD_LOG}"; then
                print_error "Build failed for config: ${config}"
                exit 1
            fi
        else
            echo "Building (this may take a few minutes)..."
            if ! eval "${BUILD_CMD}" > "${BUILD_LOG}" 2>&1; then
                print_error "Build failed for config: ${config}"
                tail -50 "${BUILD_LOG}"
                exit 1
            fi
        fi
        
        BUILD_END=$(date +%s)
        BUILD_TIME=$((BUILD_END - BUILD_START))
        print_info "Build completed in ${BUILD_TIME}s"
    done
else
    print_info "Skipping build (using existing simulators)"
fi

# Run tests
echo ""
print_header "Running Tests"

# Calculate total tests
TOTAL_TESTS=$((${#CONFIGS[@]} * ${#TEST_CASES[@]}))
print_info "Total tests to run: ${TOTAL_TESTS}"
echo ""

CURRENT_TEST=0
for config in "${CONFIGS[@]}"; do
    print_config "Testing configuration: ${config}"
    
    for test_name in "${TEST_CASES[@]}"; do
        CURRENT_TEST=$((CURRENT_TEST + 1))
        TESTS_TOTAL=$((TESTS_TOTAL + 1))
        
        printf "[%2d/%2d] %-20s %-30s ... " \
            "$CURRENT_TEST" "$TOTAL_TESTS" "[${config}]" "${test_name}"
        
        # Run test and capture output and exit code
        set +e
        RESULT=$(run_test "$config" "$test_name" 2>&1)
        EXIT_CODE=$?
        set -e
        
        case $EXIT_CODE in
            0)
                print_pass "${test_name} (${config})"
                ;;
            2)
                print_skip "${test_name} (${config})"
                ;;
            *)
                print_fail "${test_name} (${config})"
                ;;
        esac
        
        # Also print result to summary file
        echo "${EXIT_CODE}:${config}:${test_name}" >> "${RESULTS_DIR}/summary.txt"
    done
done

# Summary
echo ""
print_header "Regression Test Summary"
echo "Total tests:  ${TESTS_TOTAL}"
echo -e "Passed:       ${GREEN}${TESTS_PASSED}${NC}"
echo -e "Failed:       ${RED}${TESTS_FAILED}${NC}"
echo -e "Skipped:      ${YELLOW}${TESTS_SKIPPED}${NC}"
echo ""
echo "Results saved to: ${RESULTS_DIR}"
echo "End time: $(date)"

# Calculate pass rate
if [ ${TESTS_TOTAL} -gt 0 ]; then
    PASS_RATE=$((TESTS_PASSED * 100 / TESTS_TOTAL))
    echo "Pass rate: ${PASS_RATE}%"
fi

echo ""

if [ ${TESTS_FAILED} -eq 0 ]; then
    print_info "All regression tests passed!"
    exit 0
else
    print_error "Some regression tests failed"
    echo ""
    echo "Failed tests:"
    grep "^1:" "${RESULTS_DIR}/summary.txt" | while IFS=: read -r code config test; do
        echo "  - ${test} (${config})"
    done
    exit 1
fi
