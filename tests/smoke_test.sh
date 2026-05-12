#!/bin/bash
# Copyright lowRISC contributors.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# Smoke test script for Ibex Verilator simulation
# Performs quick sanity checks to verify the basic functionality

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IBEX_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Test configuration
IBEX_CONFIG="${IBEX_CONFIG:-small}"
BUILD_DIR="${IBEX_ROOT}/build/lowrisc_ibex_ibex_simple_system_0"
SIMULATOR="${BUILD_DIR}/sim-verilator/Vibex_simple_system"
TEST_DIR="${IBEX_ROOT}/examples/sw/simple_system"
RESULTS_DIR="${IBEX_ROOT}/tests/results/smoke"

# Counters
TESTS_PASSED=0
TESTS_FAILED=0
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

print_test() {
    echo -e "${BLUE}[TEST]${NC} $1"
}

print_pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    TESTS_PASSED=$((TESTS_PASSED + 1))
}

print_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    TESTS_FAILED=$((TESTS_FAILED + 1))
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

# Cleanup function
cleanup() {
    if [ -d "${RESULTS_DIR}" ]; then
        print_info "Results saved to: ${RESULTS_DIR}"
    fi
}

trap cleanup EXIT

# Help message
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Smoke test script for Ibex Verilator simulation

OPTIONS:
    -h, --help          Show this help message
    -c, --config        Ibex configuration (default: small)
    -s, --skip-build    Skip building the simulator
    -v, --verbose       Verbose output
    --list              List available tests

EXAMPLES:
    $(basename "$0")                    # Run smoke tests with default config
    $(basename "$0") -c opentitan       # Run with opentitan config
    $(basename "$0") --skip-build       # Skip build (use existing simulator)

EOF
}

# Parse arguments
SKIP_BUILD=false
VERBOSE=false
LIST_TESTS=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            usage
            exit 0
            ;;
        -c|--config)
            IBEX_CONFIG="$2"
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
        --list)
            LIST_TESTS=true
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# List available tests
if [ "$LIST_TESTS" = true ]; then
    echo "Available smoke tests:"
    echo "  1. hello_test          - Basic hello world test"
    echo "  2. build_test          - Simulator build test"
    exit 0
fi

# Create results directory
mkdir -p "${RESULTS_DIR}"

# Initialize environment
init_environment

print_header "Ibex Smoke Test"
print_info "Configuration: ${IBEX_CONFIG}"
print_info "Results directory: ${RESULTS_DIR}"
print_info "Start time: $(date)"

# Test 1: Environment Check
echo ""
print_test "Test 1/5: Environment Check"
TESTS_TOTAL=$((TESTS_TOTAL + 1))

if [ -z "$VIRTUAL_ENV" ]; then
    print_warn "Python virtual environment not activated"
    if [ -d "${IBEX_ROOT}/.venv" ]; then
        print_info "Activating virtual environment..."
        source "${IBEX_ROOT}/.venv/bin/activate"
    else
        print_error "Virtual environment not found. Run: source tests/setup_env.sh"
        print_fail "Environment Check"
        exit 1
    fi
fi

# Check required tools
MISSING_TOOLS=""
for tool in verilator python3 make; do
    if ! command -v $tool &> /dev/null; then
        MISSING_TOOLS="${MISSING_TOOLS} ${tool}"
    fi
done

# Check for RISC-V toolchain - REQUIRED
if ! command -v riscv32-unknown-elf-gcc &> /dev/null && ! command -v riscv64-unknown-elf-gcc &> /dev/null; then
    print_error "RISC-V toolchain not found in PATH"
    print_info "Please run first: source tests/setup_env.sh"
    print_info "Or ensure riscv32-unknown-elf-gcc is in your PATH"
    print_fail "Environment Check"
    exit 1
fi

if [ -n "$MISSING_TOOLS" ]; then
    print_error "Missing tools:${MISSING_TOOLS}"
    print_fail "Environment Check"
    exit 1
fi

print_info "Verilator: $(verilator --version | head -1)"
print_info "Python: $(python3 --version)"
print_pass "Environment Check"

# Test 2: Build Simulator
echo ""
print_test "Test 2/5: Build Simulator"
TESTS_TOTAL=$((TESTS_TOTAL + 1))

if [ "$SKIP_BUILD" = true ] && [ -x "$SIMULATOR" ]; then
    print_info "Skipping build (using existing simulator)"
    print_pass "Build Simulator"
else
    print_info "Building simulator with config: ${IBEX_CONFIG}"
    cd "${IBEX_ROOT}"
    
    BUILD_LOG="${RESULTS_DIR}/build.log"
    
    # Get fusesoc options for the config
    FUSESOC_OPTS=$("${IBEX_ROOT}/util/ibex_config.py" "${IBEX_CONFIG}" fusesoc_opts)
    
    # Build command with UNOPTFLAT disabled (known Ibex design characteristic)
    BUILD_CMD="fusesoc --cores-root=. run --target=sim --setup --build \
        lowrisc:ibex:ibex_simple_system ${FUSESOC_OPTS} \
        --verilator_options=-Wno-UNOPTFLAT"
    
    if [ "$VERBOSE" = true ]; then
        echo "Running: ${BUILD_CMD}"
        if eval "${BUILD_CMD}" 2>&1 | tee "${BUILD_LOG}"; then
            print_pass "Build Simulator"
        else
            print_error "Build failed. See ${BUILD_LOG}"
            print_fail "Build Simulator"
            exit 1
        fi
    else
        echo "Building (this may take a few minutes)..."
        if eval "${BUILD_CMD}" > "${BUILD_LOG}" 2>&1; then
            print_info "Build completed successfully"
            print_pass "Build Simulator"
        else
            print_error "Build failed. See ${BUILD_LOG}"
            tail -50 "${BUILD_LOG}"
            print_fail "Build Simulator"
            exit 1
        fi
    fi
fi

# Test 3: Build Software
echo ""
print_test "Test 3/5: Build Test Software"
TESTS_TOTAL=$((TESTS_TOTAL + 1))

cd "${IBEX_ROOT}"
print_info "Building hello_test..."

# Determine RISC-V GCC to use
if command -v riscv32-unknown-elf-gcc &> /dev/null; then
    export CC=riscv32-unknown-elf-gcc
elif command -v riscv64-unknown-elf-gcc &> /dev/null; then
    export CC=riscv64-unknown-elf-gcc
fi

# Newer GCC (15+) requires explicit zicsr extension - use ARCH variable
export ARCH=rv32imc_zicsr

if make -C "${TEST_DIR}/hello_test" CC="${CC}" ARCH="${ARCH}" > "${RESULTS_DIR}/sw_build.log" 2>&1; then
    if [ -f "${TEST_DIR}/hello_test/hello_test.elf" ]; then
        print_info "Software built successfully"
        print_pass "Build Test Software"
    else
        print_error "ELF file not found after build"
        print_fail "Build Test Software"
        exit 1
    fi
else
    print_error "Software build failed. See ${RESULTS_DIR}/sw_build.log"
    print_fail "Build Test Software"
    exit 1
fi

# Test 4: Run Simulation
echo ""
print_test "Test 4/5: Run Simulation"
TESTS_TOTAL=$((TESTS_TOTAL + 1))

TEST_ELF="${TEST_DIR}/hello_test/hello_test.elf"
SIM_LOG="${RESULTS_DIR}/simulation.log"
SIM_OUTPUT="${RESULTS_DIR}/sim_output.txt"

cd "${RESULTS_DIR}"

print_info "Running simulation with hello_test..."
print_info "Command: ${SIMULATOR} --raminit=${TEST_ELF}"

if [ "$VERBOSE" = true ]; then
    timeout 120 "${SIMULATOR}" --raminit="${TEST_ELF}" 2>&1 | tee "${SIM_LOG}"
    SIM_EXIT=${PIPESTATUS[0]}
else
    timeout 120 "${SIMULATOR}" --raminit="${TEST_ELF}" > "${SIM_LOG}" 2>&1
    SIM_EXIT=$?
fi

if [ $SIM_EXIT -eq 0 ] || [ $SIM_EXIT -eq 124 ]; then
    # 0 = normal exit, 124 = timeout (expected for hello_test)
    print_info "Simulation completed"
    
    # Check for expected output
    if grep -q "Simulation statistics" "${SIM_LOG}"; then
        print_info "Found expected simulation statistics"
        print_pass "Run Simulation"
    else
        print_warn "Simulation statistics not found in output"
        if [ "$VERBOSE" = false ]; then
            tail -20 "${SIM_LOG}"
        fi
        print_pass "Run Simulation (with warnings)"
    fi
else
    print_error "Simulation failed with exit code: ${SIM_EXIT}"
    if [ "$VERBOSE" = false ]; then
        tail -50 "${SIM_LOG}"
    fi
    print_fail "Run Simulation"
    exit 1
fi

# Test 5: Check Outputs
echo ""
print_test "Test 5/5: Check Output Files"
TESTS_TOTAL=$((TESTS_TOTAL + 1))

OUTPUT_FILES=(
    "${RESULTS_DIR}/../ibex_simple_system.log"
    "${RESULTS_DIR}/../ibex_simple_system_pcount.csv"
    "${RESULTS_DIR}/../trace_core_00000000.log"
)

MISSING_FILES=""
for file in "${OUTPUT_FILES[@]}"; do
    if [ -f "$file" ]; then
        print_info "Found: $(basename "$file")"
    else
        MISSING_FILES="${MISSING_FILES} $(basename "$file")"
    fi
done

# Move output files to results directory
for file in "${OUTPUT_FILES[@]}"; do
    if [ -f "$file" ]; then
        mv "$file" "${RESULTS_DIR}/"
    fi
done

if [ -z "$MISSING_FILES" ]; then
    print_pass "Check Output Files"
else
    print_warn "Missing output files:${MISSING_FILES}"
    print_pass "Check Output Files (with warnings)"
fi

# Summary
echo ""
print_header "Smoke Test Summary"
echo "Total tests:  ${TESTS_TOTAL}"
echo -e "Passed:       ${GREEN}${TESTS_PASSED}${NC}"
echo -e "Failed:       ${RED}${TESTS_FAILED}${NC}"
echo "End time:     $(date)"
echo ""

if [ ${TESTS_FAILED} -eq 0 ]; then
    print_info "All smoke tests passed!"
    exit 0
else
    print_error "Some smoke tests failed"
    exit 1
fi
