# SystemVerilog Processing Engine — v1 (as submitted, Spring 2025)

This snapshot is the processing engine as submitted for Digital System Design using HDL at Texas State University (Spring 2025). **For the current version, full documentation and results, see the [main branch](https://github.com/townesbrownt/systemverilog-processing-engine).**

## What v1 is

A bus-based processor: instruction ROM, 14-word × 256-bit main memory, an execution unit, a matrix ALU and an integer ALU, all sharing one 256-bit data bus. The instruction set covers 4×4 matrix multiply, add, subtract, transpose and scale, plus 16-bit integer add, subtract, multiply and divide.

- `rtl/Execution.sv`, `rtl/MatrixAlu.sv`, `rtl/IntegerAlu.sv`: my modules
- `rtl/Instruct.sv`, `rtl/MainMem.sv`, `rtl/Top.sv`, `rtl/testBench.sv`, `rtl/params.vh`: course-provided framework (Mark W. Welker)
- `docs/images/`: v1 simulation output passing the course memory check

## Known issues (fixed in v2)

v1 passes the course's memory check in simulation. The self-checking test suite added later showed:

1. An internal register used as the second operand returned X (undefined).
2. Scale-immediate ignored its immediate value (hard-coded ×8).
3. The execution state machine kept its registers in an `always_comb` block: synthesis inferred 13 latches and a combinational loop, and Stop used `$stop`.
4. MMult2 / MMult3 were not implemented, and overflow / divide-by-zero were not reported.

Result: 14 of the final 44 tests pass. Thanks to Justin for debugging help on v1; ChatGPT was also used for troubleshooting.
