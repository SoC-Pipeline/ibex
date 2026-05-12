#!/bin/bash
# Copyright lowRISC contributors.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# Environment setup script for Ibex testing
# Usage: source tests/setup_env.sh [verilator_version]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IBEX_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERILATOR_VERSION="${1:-v5.010}"

echo "============================================"
echo "Ibex Test Environment Setup"
echo "============================================"
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if module command is available
if ! command -v module &> /dev/null; then
    print_warn "'module' command not found. Assuming tools are already in PATH."
else
    # Load RISC-V toolchain
    print_info "Loading RISC-V toolchain..."
    if module load riscv-toolchain/master-v20251230 2>/dev/null; then
        print_info "RISC-V toolchain loaded successfully"
    else
        print_warn "Failed to load riscv-toolchain/master-v20251230"
        print_warn "Please ensure RISC-V toolchain is in PATH"
    fi

    # Load Verilator
    print_info "Loading Verilator ${VERILATOR_VERSION}..."
    if module load openEDA/verilator/${VERILATOR_VERSION} 2>/dev/null; then
        print_info "Verilator ${VERILATOR_VERSION} loaded successfully"
    else
        print_error "Failed to load Verilator ${VERILATOR_VERSION}"
        print_error "Available versions:"
        module avail openEDA/verilator/ 2>/dev/null || echo "  (cannot list available modules)"
        return 1
    fi
fi

# Check tool availability
echo ""
print_info "Checking tool availability..."

# Check Verilator
if command -v verilator &> /dev/null; then
    VERILATOR_VER=$(verilator --version | head -1)
    print_info "Verilator: ${VERILATOR_VER}"
else
    print_error "Verilator not found in PATH"
    return 1
fi

# Check RISC-V GCC
if command -v riscv32-unknown-elf-gcc &> /dev/null; then
    RISCV_GCC_VER=$(riscv32-unknown-elf-gcc --version | head -1)
    print_info "RISC-V GCC: ${RISCV_GCC_VER}"
elif command -v riscv64-unknown-elf-gcc &> /dev/null; then
    RISCV_GCC_VER=$(riscv64-unknown-elf-gcc --version | head -1)
    print_info "RISC-V GCC: ${RISCV_GCC_VER}"
else
    print_error "RISC-V GCC not found in PATH"
    return 1
fi

# Check Python
if command -v python3 &> /dev/null; then
    PYTHON_VER=$(python3 --version)
    print_info "Python: ${PYTHON_VER}"
else
    print_error "Python3 not found in PATH"
    return 1
fi

echo ""

# Setup Python virtual environment
VENV_DIR="${IBEX_ROOT}/.venv"

if [ ! -d "${VENV_DIR}" ]; then
    print_info "Creating Python virtual environment..."
    cd "${IBEX_ROOT}"
    python3 -m venv .venv
    print_info "Virtual environment created at ${VENV_DIR}"
else
    print_info "Found existing virtual environment at ${VENV_DIR}"
fi

# Activate virtual environment
print_info "Activating virtual environment..."
source "${VENV_DIR}/bin/activate"

# Install/upgrade pip dependencies
if [ -f "${IBEX_ROOT}/python-requirements.txt" ]; then
    print_info "Installing Python dependencies..."
    pip install -q --upgrade pip
    pip install -q -r "${IBEX_ROOT}/python-requirements.txt"
    print_info "Python dependencies installed"
else
    print_warn "python-requirements.txt not found"
fi

echo ""
print_info "Environment setup complete!"
print_info "Working directory: ${IBEX_ROOT}"
echo ""
print_info "Available commands:"
echo "  make build-simple-system    - Build Simple System simulation"
echo "  tests/smoke_test.sh         - Run smoke tests"
echo "  tests/regression_test.sh    - Run regression tests"
echo ""

# Return to ibex root
cd "${IBEX_ROOT}"

# Export environment variables
export IBEX_ROOT
export VERILATOR_VERSION
