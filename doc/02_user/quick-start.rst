Quick Start Guide
=================

This guide will help you get started with Ibex quickly. You'll learn how to set up the environment, run a simulation, and generate PPA reports.

**Last Updated**: 2026-04-06

Table of Contents
-----------------

- `Prerequisites`_
- `Environment Setup`_
- `Tool Requirements`_
- `Running Your First Simulation`_
- `Configuration Options`_
- `Generating PPA Reports`_
- `Troubleshooting`_

Prerequisites
-------------

Before starting, ensure you have:

- Linux-based operating system (Ubuntu 20.04+ recommended)
- Python 3.10 or newer
- Git
- C++ compiler (GCC or Clang)
- At least 4GB RAM for simulation

Environment Setup
-----------------

1. Create Python Virtual Environment
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

We recommend using a Python virtual environment to avoid conflicts with system packages:

.. code-block:: bash

   # Create virtual environment
   python3 -m venv .venv

   # Activate it
   source .venv/bin/activate

   # Upgrade pip
   pip install --upgrade pip

2. Install Python Dependencies
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Install the required Python packages:

.. code-block:: bash

   pip install -r python-requirements.txt

This will install FuseSoC and other dependencies.

3. Install System Dependencies
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

On Debian/Ubuntu systems:

.. code-block:: bash

   sudo apt-get update
   sudo apt-get install -y libelf-dev srecord

On other systems, install equivalent packages for:

- ``libelf`` - For ELF file processing
- ``srecord`` - For memory file conversion

Tool Requirements
-----------------

Required Tools
~~~~~~~~~~~~~~

Verilator (Recommended for beginners)
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Verilator is the recommended open-source simulator. **Note**: Package manager versions are often too old. Build from source:

.. code-block:: bash

   git clone https://github.com/verilator/verilator
   cd verilator
   git checkout v5.006  # Check tool_requirements.py for current version
   autoconf
   ./configure
   make -j$(nproc)
   sudo make install

RISC-V GCC Toolchain
^^^^^^^^^^^^^^^^^^^^

Download the pre-built toolchain from lowRISC:

.. code-block:: bash

   # Download from GitHub releases
   wget https://github.com/lowRISC/lowrisc-toolchains/releases/download/20230427-1/lowrisc-toolchain-gcc-rv32imcb-20230427-1.tar.xz
   tar -xf lowrisc-toolchain-gcc-rv32imcb-20230427-1.tar.xz
   export PATH=$PWD/lowrisc-toolchain-gcc-rv32imcb-20230427-1/bin:$PATH

Or add to your ``~/.bashrc``:

.. code-block:: bash

   export PATH=/path/to/lowrisc-toolchain-gcc-rv32imcb-20230427-1/bin:$PATH
   export RISCV_GCC=/path/to/lowrisc-toolchain-gcc-rv32imcb-20230427-1/bin/riscv32-unknown-elf-gcc

Supported Simulators
~~~~~~~~~~~~~~~~~~~~

+-------------------+---------------+---------------------------+
| Simulator         | Type          | Notes                     |
+===================+===============+===========================+
| Verilator         | Open Source   | Recommended for beginners |
+-------------------+---------------+---------------------------+
| Synopsys VCS      | Commercial    | Full UVM support          |
+-------------------+---------------+---------------------------+
| Cadence Xcelium   | Commercial    | Good SystemVerilog support|
+-------------------+---------------+---------------------------+
| Mentor Questa     | Commercial    | Industry standard         |
+-------------------+---------------+---------------------------+
| Aldec Riviera Pro | Commercial    | Alternative option        |
+-------------------+---------------+---------------------------+

Tools for Synthesis (Optional)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

To generate PPA reports, you'll need:

- **sv2v** - SystemVerilog to Verilog converter
- **Yosys** - Open-source synthesis tool
- **OpenSTA** - Static timing analysis

Install these from source:

.. code-block:: bash

   # sv2v
   git clone https://github.com/zachjs/sv2v
   cd sv2v
   make
   cd ..

   # Yosys
   git clone https://github.com/YosysHQ/yosys
   cd yosys
   make -j$(nproc)
   sudo make install
   cd ..

   # OpenSTA
   git clone https://github.com/The-OpenROAD-Project/OpenSTA
   cd OpenSTA
   mkdir build && cd build
   cmake ..
   make -j$(nproc)
   sudo make install

Known Issues
~~~~~~~~~~~~

The following tools are **NOT supported** due to insufficient SystemVerilog support:

- Intel (Altera) Quartus Prime Lite/Standard
- Icarus Verilog

Yosys cannot be used directly with Ibex RTL but works through sv2v preprocessing.

Running Your First Simulation
------------------------------

1. Build the Simple System Simulator
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

The Simple System is a minimal Ibex-based system for simulation:

.. code-block:: bash

   make build-simple-system

This uses the default ``small`` configuration. The build may take 5-10 minutes on first run.

2. Compile Test Software
~~~~~~~~~~~~~~~~~~~~~~~~

Build the hello world example:

.. code-block:: bash

   make -C examples/sw/simple_system/hello_test

This produces:

- ``hello_test.elf`` - ELF executable
- ``hello_test.vmem`` - Verilog memory file

3. Run the Simulation
~~~~~~~~~~~~~~~~~~~~~

Execute the simulator with the compiled binary:

.. code-block:: bash

   ./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
       --raminit=examples/sw/simple_system/hello_test/hello_test.elf

Common Options
^^^^^^^^^^^^^^

+---------------+-------------------------------------------+
| Option        | Description                               |
+===============+===========================================+
| ``-t``        | Enable waveform tracing (generates .fst)  |
+---------------+-------------------------------------------+
| ``--raminit`` | Initialize memory with ELF or VMEM file   |
+---------------+-------------------------------------------+

Example with tracing:

.. code-block:: bash

   ./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
       -t --raminit=examples/sw/simple_system/hello_test/hello_test.elf

4. View Output
~~~~~~~~~~~~~~

The simulation produces several output files:

- ``ibex_simple_system.log`` - ASCII output from the program
- ``ibex_simple_system_pcount.csv`` - Performance counter data
- ``trace_core_00000000.log`` - Instruction execution trace
- ``ibex_simple_system.fst`` - Waveform trace (if ``-t`` was used)

View the trace with GTKWave:

.. code-block:: bash

   gtkwave ibex_simple_system.fst

Expected Output
^^^^^^^^^^^^^^^

When running hello_test, you should see:

.. code-block:: text

   Simulation statistics
   =====================
   Executed cycles:  633
   Wallclock time:   0.013 s
   Simulation speed: 48692.3 cycles/s (48.6923 kHz)

   Performance Counters
   ====================
   Cycles:                     483
   NONE:                       0
   Instructions Retired:       266
   LSU Busy:                   59
   Fetch Wait:                 16
   Loads:                      21
   Stores:                     38
   Jumps:                      46
   Conditional Branches:       53
   Taken Conditional Branches: 48
   Compressed Instructions:    182

Configuration Options
---------------------

Ibex is highly configurable. Configurations are defined in ``ibex_configs.yaml``.

Available Configurations
~~~~~~~~~~~~~~~~~~~~~~~~

+----------------------+----------------------------------+------------------------------------------+
| Configuration        | Description                      | Key Features                             |
+======================+==================================+==========================================+
| ``small``            | Minimal configuration            | RV32IMC, 3-cycle mult, 2-stage pipeline  |
+----------------------+----------------------------------+------------------------------------------+
| ``maxperf``          | Maximum performance              | RV32IMC, 1-cycle mult, writeback stage   |
+----------------------+----------------------------------+------------------------------------------+
| ``opentitan``        | OpenTitan configuration          | Full features including PMP, icache, ECC |
+-----------------------+----------------------------------+------------------------------------------+
| ``maxperf-pmp-bmfull``| Max perf + PMP + Bitmanip        | All B extensions, 16 PMP regions         |
+-----------------------+----------------------------------+------------------------------------------+

Using Different Configurations
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Set the ``IBEX_CONFIG`` environment variable:

.. code-block:: bash

   # Build with opentitan configuration
   IBEX_CONFIG=opentitan make build-simple-system

Or use FuseSoC directly with config options:

.. code-block:: bash

   fusesoc --cores-root=. run --target=sim --setup --build \
       lowrisc:ibex:ibex_simple_system \
       $(./util/ibex_config.py opentitan fusesoc_opts)

Configuration Tool
~~~~~~~~~~~~~~~~~~

The ``ibex_config.py`` tool converts named configurations to FuseSoC options:

.. code-block:: bash

   # See FuseSoC options for a configuration
   ./util/ibex_config.py small fusesoc_opts

   # See options for opentitan config
   ./util/ibex_config.py opentitan fusesoc_opts

Generating PPA Reports
----------------------

PPA (Power, Performance, Area) reports can be generated using the synthesis flow.

**Note**: This flow is experimental and for research purposes only.

1. Setup Synthesis Environment
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Create the configuration file:

.. code-block:: bash

   cd syn/
   cp syn_setup.example.sh syn_setup.sh

Edit ``syn_setup.sh`` and set the cell library path:

.. code-block:: bash

   export LR_SYNTH_CELL_LIBRARY_PATH=/path/to/NangateOpenCellLibrary_typical.lib
   export LR_SYNTH_CELL_LIBRARY_NAME=nangate

Download Nangate45 library from `OpenROAD <https://github.com/The-OpenROAD-Project/OpenROAD-flow/tree/master/flow/platforms/nangate45>`_.

2. Run Synthesis
~~~~~~~~~~~~~~~~

Execute the synthesis script:

.. code-block:: bash

   ./syn_yosys.sh

This will:

1. Convert SystemVerilog to Verilog using sv2v
2. Run synthesis with Yosys
3. Perform static timing analysis with OpenSTA

3. View Reports
~~~~~~~~~~~~~~~

Output is placed in ``syn/syn_out/ibex_<timestamp>/``:

.. code-block:: text

   syn_out/ibex_<timestamp>/
   ├── reports/
   │   ├── area.rpt              # Area report
   │   └── timing/
   │       ├── overall.rpt       # Overall timing
   │       ├── reg2reg.rpt       # Register to register paths
   │       ├── in2reg.rpt        # Input to register paths
   │       ├── reg2out.rpt       # Register to output paths
   │       └── *.csv.rpt         # CSV format reports
   └── generated/
       └── ibex_top_netlist.v    # Post-synthesis netlist

Area Report
^^^^^^^^^^^

The ``area.rpt`` shows:

- Total cell area
- Per-cell-type instance counts

Timing Reports
^^^^^^^^^^^^^^

Timing reports include:

- **WNS** (Worst Negative Slack) - Determines maximum frequency
- **Setup/hold violations**
- **Path delays** broken down by component

Troubleshooting
---------------

Verilator Version Too Old
~~~~~~~~~~~~~~~~~~~~~~~~~

**Problem**: Build fails with SystemVerilog errors

**Solution**: Build Verilator from source (see `Tool Requirements`_)

.. code-block:: bash

   # Check Verilator version
   verilator --version
   # Should be v5.0 or newer

RISC-V Toolchain Not Found
~~~~~~~~~~~~~~~~~~~~~~~~~~

**Problem**: ``make`` fails with "riscv32-unknown-elf-gcc: command not found"

**Solution**: Download and set up the toolchain:

.. code-block:: bash

   export PATH=/path/to/toolchain/bin:$PATH
   export RISCV_GCC=/path/to/toolchain/bin/riscv32-unknown-elf-gcc

FuseSoC Errors
~~~~~~~~~~~~~~

**Problem**: "No such command" or core not found

**Solution**: Ensure you're in the repository root and virtual environment is active:

.. code-block:: bash

   cd /path/to/ibex
   source .venv/bin/activate

Synthesis Dependencies Missing
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

**Problem**: ``syn_yosys.sh`` fails

**Solution**: Install all synthesis tools:

- sv2v
- Yosys
- OpenSTA

And set the cell library path in ``syn_setup.sh``.

Missing libelf
~~~~~~~~~~~~~~

**Problem**: Compilation errors about ``libelf``

**Solution**: Install development libraries:

.. code-block:: bash

   # Debian/Ubuntu
   sudo apt-get install libelf-dev

   # Fedora/RHEL
   sudo dnf install elfutils-libelf-devel

Simulation Won't Start
~~~~~~~~~~~~~~~~~~~~~~

**Problem**: Simulator exits immediately

**Solution**: Check:

1. ELF file exists and path is correct
2. File permissions allow reading
3. Try using absolute path for ``--raminit``

Next Steps
----------

- Read the `full documentation <https://ibex-core.readthedocs.io/>`_
- Explore the :doc:`examples` directory
- Learn about :doc:`configuration` options
- Check out the :doc:`../03_reference/verification` environment

Getting Help
------------

- **Documentation**: https://ibex-core.readthedocs.io/
- **Issues**: https://github.com/lowRISC/ibex/issues
- **Chat**: https://lowrisc.zulipchat.com/#narrow/stream/198227-ibex