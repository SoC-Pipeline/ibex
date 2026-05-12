#!/usr/bin/env bash

# Copyright lowRISC contributors.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

IBEX_CONFIG="${IBEX_CONFIG:-small}"
VENV_DIR="${SCRIPT_DIR}/.venv"
PYTHON_REQS="${SCRIPT_DIR}/python-requirements.txt"
SYN_DIR="${SCRIPT_DIR}/syn"
SPIKE_SRC_DIR="${SPIKE_SRC_DIR:-${SCRIPT_DIR}/external/riscv-isa-sim}"
SPIKE_BUILD_DIR="${SPIKE_BUILD_DIR:-${SCRIPT_DIR}/build/riscv-isa-sim}"
SPIKE_INSTALL_DIR="${SPIKE_INSTALL_DIR:-${SCRIPT_DIR}/build/spike}"

usage() {
  cat <<'EOF'
Usage: ./build.sh <command> [options]

Commands:
  sim       Run the Verilator simple-system smoke test
  lint      Run the core tracing lint target
  spike     Build and install the Ibex cosim Spike into build/spike
  cosim     Build and run the Verilator simple-system Spike co-simulation
  synth     Run the Yosys synthesis flow (also emits STA reports)
  sta       Re-run OpenSTA reports on the latest synthesis output
  clean     Remove generated build, test, and synthesis outputs
  help      Show this help

Common environment:
  IBEX_CONFIG=<name>      Ibex config for sim/lint (default: small)
  SKIP_PIP_INSTALL=1     Reuse .venv without reinstalling Python packages
  SYN_OUT_DIR=<path>     Synthesis output directory for synth/sta
  JOBS=<n>                Parallel build jobs for Spike (default: nproc)
  SPIKE_SRC_DIR=<path>    riscv-isa-sim source directory (default: external/riscv-isa-sim)
  SPIKE_INSTALL_DIR=<path> Spike install prefix (default: build/spike)
  COSIM_ELF=<path>        ELF to run with cosim (default: CoreMark)
  COSIM_SPIKE_COMMIT_LOG=<path>
                           Spike commit log path (default: build/cosim/spike_commit.log;
                           set to empty to disable)
  COREMARK_RV_ISA=<isa>   CoreMark -march value for cosim (default: rv32im_zicsr)

Examples:
  ./build.sh
  ./build.sh sim
  ./build.sh spike
  ./build.sh cosim
  IBEX_CONFIG=opentitan ./build.sh lint
  ./build.sh synth
  ./build.sh sta
  ./build.sh clean
EOF
}

info() {
  echo "[INFO] $*"
}

warn() {
  echo "[WARN] $*" >&2
}

error() {
  echo "[ERROR] $*" >&2
  exit 1
}

source_module_init() {
  if [ -f /usr/share/modules/init/bash ]; then
    # shellcheck source=/dev/null
    source /usr/share/modules/init/bash 2>/dev/null || true
  elif [ -f /usr/share/Modules/init/bash ]; then
    # shellcheck source=/dev/null
    source /usr/share/Modules/init/bash 2>/dev/null || true
  elif [ -f /etc/profile.d/modules.sh ]; then
    # shellcheck source=/dev/null
    source /etc/profile.d/modules.sh 2>/dev/null || true
  fi
}

try_module_load() {
  local module_name="$1"

  if command -v module >/dev/null 2>&1; then
    module load "${module_name}" >/dev/null 2>&1 || true
  fi
}

load_common_modules() {
  source_module_init
  try_module_load riscv-toolchain/master-v20251230
  try_module_load openEDA/verilator/v5.010
}

load_synth_modules() {
  source_module_init
  try_module_load openEDA/sv2v
  try_module_load openEDA/yosys/v0.64
  try_module_load openEDA/openSTA/master
}

require_tool() {
  local tool="$1"

  if ! command -v "${tool}" >/dev/null 2>&1; then
    error "Required tool not found in PATH: ${tool}"
  fi
}

require_riscv_toolchain() {
  if command -v riscv32-unknown-elf-gcc >/dev/null 2>&1; then
    export CC="${CC:-riscv32-unknown-elf-gcc}"
  elif command -v riscv64-unknown-elf-gcc >/dev/null 2>&1; then
    export CC="${CC:-riscv64-unknown-elf-gcc}"
  else
    error "RISC-V GCC not found. Expected riscv32-unknown-elf-gcc or riscv64-unknown-elf-gcc."
  fi
}

setup_venv() {
  require_tool python3

  if [ ! -d "${VENV_DIR}" ]; then
    info "Creating Python virtual environment: ${VENV_DIR}"
    python3 -m venv "${VENV_DIR}"
  fi

  # shellcheck source=/dev/null
  source "${VENV_DIR}/bin/activate"

  if [ "${SKIP_PIP_INSTALL:-0}" != "1" ]; then
    if [ -f "${PYTHON_REQS}" ]; then
      info "Installing Python dependencies from python-requirements.txt"
      python3 -m pip install --upgrade pip
      python3 -m pip install -r "${PYTHON_REQS}"
    else
      warn "python-requirements.txt not found; skipping Python dependency install"
    fi
  else
    info "Skipping Python dependency install because SKIP_PIP_INSTALL=1"
  fi
}

setup_sim_env() {
  load_common_modules
  setup_venv
  mkdir -p "${SCRIPT_DIR}/.cache/ccache" "${SCRIPT_DIR}/.cache/ccache-tmp"
  export CCACHE_DIR="${CCACHE_DIR:-${SCRIPT_DIR}/.cache/ccache}"
  export CCACHE_TEMPDIR="${CCACHE_TEMPDIR:-${SCRIPT_DIR}/.cache/ccache-tmp}"
  require_tool fusesoc
  require_tool verilator
  require_tool make
  require_riscv_toolchain
  export IBEX_CONFIG
  export ARCH="${ARCH:-rv32imc_zicsr}"
}

setup_lint_env() {
  load_common_modules
  setup_venv
  require_tool fusesoc
  require_tool verilator
  require_tool make
  export IBEX_CONFIG
}

setup_synth_env() {
  load_synth_modules
  setup_venv
  require_tool sv2v
  require_tool yosys
  require_tool sta
}

setup_spike_build_env() {
  load_common_modules
  require_tool make
  require_tool gcc
  require_tool g++
  require_tool pkg-config
}

setup_cosim_env() {
  setup_sim_env
  require_tool pkg-config
}

require_spike_source() {
  if [ ! -x "${SPIKE_SRC_DIR}/configure" ]; then
    error "Spike configure script not found at ${SPIKE_SRC_DIR}/configure"
  fi
}

check_spike_source_cosim_api() {
  local processor_h="${SPIKE_SRC_DIR}/riscv/processor.h"
  local branch="unknown"

  if [ -d "${SPIKE_SRC_DIR}/.git" ]; then
    branch="$(git -C "${SPIKE_SRC_DIR}" branch --show-current 2>/dev/null || echo unknown)"
  fi

  if [ ! -f "${processor_h}" ]; then
    error "Spike processor header not found in source: ${processor_h}"
  fi

  if ! grep -q "set_ibex_flags" "${processor_h}" ||
     ! grep -q "set_debug_module_range" "${processor_h}" ||
     ! grep -q "set_mhpm_counter_num" "${processor_h}"; then
    error "Spike source at ${SPIKE_SRC_DIR} is not the Ibex cosim fork/API (current branch: ${branch}). Check out the lowRISC ibex_cosim branch and rerun ./build.sh spike."
  fi
}

check_spike_cosim_api() {
  local processor_h="${SPIKE_INSTALL_DIR}/include/riscv/processor.h"

  if [ ! -f "${processor_h}" ]; then
    error "Spike processor header not found after install: ${processor_h}"
  fi

  if ! grep -q "set_ibex_flags" "${processor_h}" ||
     ! grep -q "set_debug_module_range" "${processor_h}" ||
     ! grep -q "set_mhpm_counter_num" "${processor_h}"; then
    error "Installed Spike is missing Ibex cosim APIs. Check out the lowRISC ibex_cosim branch in ${SPIKE_SRC_DIR} and rebuild."
  fi
}

check_spike_pkg_config() {
  local pc_path="${SPIKE_INSTALL_DIR}/lib/pkgconfig"

  if ! PKG_CONFIG_PATH="${pc_path}${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}" \
       pkg-config --exists "riscv-riscv riscv-disasm riscv-fdt"; then
    error "Installed Spike pkg-config files are incomplete. Expected riscv-riscv, riscv-disasm, and riscv-fdt under ${pc_path}."
  fi
}

activate_spike_install() {
  export PATH="${SPIKE_INSTALL_DIR}/bin:${PATH}"
  export PKG_CONFIG_PATH="${SPIKE_INSTALL_DIR}/lib/pkgconfig${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"
  export LD_LIBRARY_PATH="${SPIKE_INSTALL_DIR}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
}

ensure_spike_install() {
  if [ ! -f "${SPIKE_INSTALL_DIR}/include/riscv/processor.h" ]; then
    info "Spike cosim install not found; building it first"
    run_spike
  fi

  check_spike_cosim_api
  check_spike_pkg_config
}

run_sim() {
  setup_sim_env
  exec "${SCRIPT_DIR}/tests/smoke_test.sh" "$@"
}

run_lint() {
  setup_lint_env
  make lint-core-tracing "$@"
}

run_spike() {
  local jobs="${JOBS:-}"

  setup_spike_build_env
  require_spike_source
  check_spike_source_cosim_api

  if [ -z "${jobs}" ]; then
    jobs="$(nproc 2>/dev/null || echo 1)"
  fi

  info "Configuring Spike from ${SPIKE_SRC_DIR}"
  info "Build directory: ${SPIKE_BUILD_DIR}"
  info "Install prefix: ${SPIKE_INSTALL_DIR}"
  mkdir -p "${SPIKE_BUILD_DIR}" "${SPIKE_INSTALL_DIR}"

  (
    cd "${SPIKE_BUILD_DIR}"
    "${SPIKE_SRC_DIR}/configure" \
      --enable-commitlog \
      --enable-misaligned \
      --prefix="${SPIKE_INSTALL_DIR}"
    make -j"${jobs}"
    make install
  )

  check_spike_cosim_api
  check_spike_pkg_config

  info "Spike cosim install is ready."
  info "Use: export PATH=${SPIKE_INSTALL_DIR}/bin:\$PATH"
  info "Use: export PKG_CONFIG_PATH=${SPIKE_INSTALL_DIR}/lib/pkgconfig:\$PKG_CONFIG_PATH"
}

run_cosim() {
  local cosim_elf="${COSIM_ELF:-${SCRIPT_DIR}/examples/sw/benchmarks/coremark/coremark.elf}"
  local coremark_rv_isa="${COREMARK_RV_ISA:-rv32im_zicsr}"
  local sim_bin="${SCRIPT_DIR}/build/lowrisc_ibex_ibex_simple_system_cosim_0/sim-verilator/Vibex_simple_system"
  local cosim_log="${COSIM_LOG:-${SCRIPT_DIR}/build/cosim/coremark.log}"
  local spike_commit_log="${COSIM_SPIKE_COMMIT_LOG-${SCRIPT_DIR}/build/cosim/spike_commit.log}"

  setup_cosim_env
  ensure_spike_install
  activate_spike_install

  info "Checking Spike pkg-config setup"
  "${SCRIPT_DIR}/dv/verilator/simple_system_cosim/util/ibex_cosim_setup_check.sh"

  info "Building simple-system cosim simulator"
  fusesoc --cores-root=. run --target=sim --setup --build \
    lowrisc:ibex:ibex_simple_system_cosim \
    --RV32E=0 \
    --RV32M=ibex_pkg::RV32MFast

  if [ "${cosim_elf}" = "${SCRIPT_DIR}/examples/sw/benchmarks/coremark/coremark.elf" ]; then
    info "Building CoreMark for cosim (${coremark_rv_isa})"
    make -C "${SCRIPT_DIR}/examples/sw/benchmarks/coremark" \
      SUPPRESS_PCOUNT_DUMP=1 \
      RV_ISA="${coremark_rv_isa}"
  fi

  if [ ! -x "${sim_bin}" ]; then
    error "Cosim simulator not found after build: ${sim_bin}"
  fi

  if [ ! -f "${cosim_elf}" ]; then
    error "Cosim ELF not found: ${cosim_elf}"
  fi

  mkdir -p "$(dirname "${cosim_log}")"
  if [ -n "${spike_commit_log}" ]; then
    mkdir -p "$(dirname "${spike_commit_log}")"
    info "Writing Spike commit log to: ${spike_commit_log}"
  else
    info "Spike commit log disabled because COSIM_SPIKE_COMMIT_LOG is empty"
  fi

  info "Running cosim ELF: ${cosim_elf}"
  SPIKE_COMMIT_LOG="${spike_commit_log}" \
    "${sim_bin}" --meminit=ram,"${cosim_elf}" "$@" | tee "${cosim_log}"

  if ! grep -q "Co-simulation matched" "${cosim_log}"; then
    error "Cosim run did not report a successful match. See ${cosim_log}"
  fi

  info "Cosim completed successfully. Log: ${cosim_log}"
}

ensure_syn_setup() {
  if [ ! -f "${SYN_DIR}/syn_setup.sh" ]; then
    error "Missing syn/syn_setup.sh. Create it with: cd syn && cp syn_setup.example.sh syn_setup.sh, then set LR_SYNTH_CELL_LIBRARY_PATH and LR_SYNTH_CELL_LIBRARY_NAME."
  fi
}

run_synth() {
  setup_synth_env
  ensure_syn_setup

  if [ -n "${SYN_OUT_DIR:-}" ]; then
    info "Running synthesis flow into ${SYN_OUT_DIR}"
    (cd "${SYN_DIR}" && ./syn_yosys.sh "${SYN_OUT_DIR}")
  else
    info "Running synthesis flow"
    (cd "${SYN_DIR}" && ./syn_yosys.sh)
  fi
}

latest_syn_out_dir() {
  if [ -n "${SYN_OUT_DIR:-}" ]; then
    printf '%s\n' "${SYN_OUT_DIR}"
    return
  fi

  find "${SYN_DIR}/syn_out" -mindepth 1 -maxdepth 1 -type d -name 'ibex_*' \
    -printf '%T@ %p\n' 2>/dev/null | sort -nr | sed -n '1s/^[^ ]* //p'
}

run_sta() {
  local out_dir

  setup_synth_env
  ensure_syn_setup

  out_dir="$(latest_syn_out_dir)"
  if [ -z "${out_dir}" ]; then
    error "No synthesis output found. Run ./build.sh synth first, or set SYN_OUT_DIR."
  fi

  info "Re-running OpenSTA reports for ${out_dir}"
  (cd "${SYN_DIR}" && \
    source ./syn_setup.sh "${out_dir}" && \
    mkdir -p "${LR_SYNTH_OUT_DIR}/log" "${LR_SYNTH_OUT_DIR}/reports/timing" && \
    sta ./tcl/sta_run_reports.tcl | tee "${LR_SYNTH_OUT_DIR}/log/sta.log" && \
    ./translate_timing_rpts.sh)
}

run_clean() {
  info "Removing generated build and report outputs"
  rm -rf \
    "${SCRIPT_DIR}/build" \
    "${SCRIPT_DIR}/.cache" \
    "${SCRIPT_DIR}/tests/results" \
    "${SYN_DIR}/syn_out" \
    "${SCRIPT_DIR}/ibex_simple_system.log" \
    "${SCRIPT_DIR}/ibex_simple_system_pcount.csv" \
    "${SCRIPT_DIR}"/trace_core_*.log \
    "${SCRIPT_DIR}/ibex_simple_system.fst"

  info "Kept ${VENV_DIR}. Remove it manually if a full Python environment reset is needed."
}

cmd="${1:-help}"
if [ "$#" -gt 0 ]; then
  shift
fi

case "${cmd}" in
  help|-h|--help)
    usage
    ;;
  sim)
    run_sim "$@"
    ;;
  lint)
    run_lint "$@"
    ;;
  spike)
    run_spike "$@"
    ;;
  cosim)
    run_cosim "$@"
    ;;
  synth)
    run_synth "$@"
    ;;
  sta)
    run_sta "$@"
    ;;
  clean)
    run_clean "$@"
    ;;
  *)
    usage
    error "Unknown command: ${cmd}"
    ;;
esac
