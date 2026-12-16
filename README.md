# SystemVerilog Processing Engine — v2 (synthesizable rewrite)

This snapshot is v2. **For the current version, full documentation and timing results, see the [main branch](https://github.com/townesbrownt/systemverilog-processing-engine).**

## What changed from v1

- **Execution unit rewritten as a two-process state machine.** Every register lives in `always_ff`, and control is `always_comb` with defaults. The execution unit now infers **0 latches** (v1: 13 plus a combinational loop). Stop enters a Halt state.
- **Two datapath bugs fixed:**
  - An internal register used as operand 2 no longer returns X.
  - Scale-immediate now sends and uses the real immediate.
- **ALU handshake:** the execution unit polls the ALU's Done bit instead of assuming one-cycle ALUs. The ALUs report overflow, divide-by-zero and unsupported opcodes.
- **MMult2 (4×2 · 2×4) and MMult3 (2×4 · 4×2)** implemented.
- **Bus protocol:** a unit drives the bus only while addressed with `nRead` low.

## Verification

`model/isa_model.py` is a Python reference model that reproduces every value in the instructor's check. `tb/tb_program.sv` is a self-checking testbench, and `scripts/run_tests.sh` runs the suite. v2 passes **43/43 tests in Icarus Verilog and Verilator** (v1: 13/43).

In Vivado on an Artix-7, v2's estimated maximum clock is about 27 MHz, limited by a single-cycle divider. v3 raises it to about 48 MHz.
