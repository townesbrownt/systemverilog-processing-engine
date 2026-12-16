# SystemVerilog Processing Engine

A small bus-based processor in SystemVerilog that runs integer and 4×4 matrix instructions: an instruction ROM, main memory, an execution unit (state machine), a matrix ALU and an integer ALU, all sharing one 256-bit data bus. Final project for Digital System Design using HDL at Texas State University (Spring 2025), revisited and fixed in December 2026.

The project has two tagged versions:

- **[`v1`](https://github.com/townesbrownt/systemverilog-processing-engine/tree/v1)** is the design as submitted. It passed the course's memory check in simulation.
- **[`v2`](https://github.com/townesbrownt/systemverilog-processing-engine/tree/v2)** adds a self-checking test suite, which exposed three bugs and a design that couldn't be synthesized. v2 fixes all of them and adds the two missing matrix operations.

## Architecture

```
            ┌──────────────┐   address[15:0], nRead, nWrite (driven by the execution unit)
            │  Execution   │──────────────────────────────────────────────┐
            │  unit (FSM)  │                                              │
            └──────┬───────┘                                              │
                   │ 256-bit DataBus (tri-state, one driver at a time)    │
   ┌───────────────┼───────────────┬───────────────┬───────────────┐      │
┌──┴─────────┐ ┌───┴────────┐ ┌────┴───────┐ ┌─────┴──────┐        │      │
│Instruction │ │   Main     │ │  Matrix    │ │  Integer   │  ◄─────┴──────┘
│ memory     │ │  memory    │ │   ALU      │ │   ALU      │
│ 13 × 32 b  │ │ 14 × 256 b │ │ 4×4 × 16 b │ │   16 b     │
└────────────┘ └────────────┘ └────────────┘ └────────────┘
```

`address[15:12]` selects a unit and `address[11:0]` selects a word or register inside it. The execution unit is the only bus master. It changes the bus on the rising clock edge, the other units act on the falling edge, and a unit drives `DataBus` only while it is addressed with `nRead` low.

Each instruction runs as a fixed sequence of bus transactions:

`Fetch → Decode → Src1 → WrSrc1 → Src2 → WrSrc2 → Start → WaitDone → ReadResult → WriteBack`

The execution unit polls the ALU's status register for a Done bit instead of assuming a fixed latency, so a slower multi-cycle ALU would drop in without changes.

## Instruction set

Each instruction is 32 bits: `opcode[31:24] | dest[23:16] | src1[15:8] | src2[7:0]`. An operand byte `0x0n` means main memory word *n*, and `0x1n` means internal register *n* (0–3).

| Opcode | Mnemonic | Operation |
|---|---|---|
| `00` | MMult1 | 4×4 · 4×4 matrix multiply |
| `01` | MMult2 | 4×2 · 2×4 → 4×4 (v2) |
| `02` | MMult3 | 2×4 · 4×2 → 2×2 (v2) |
| `03` / `04` | MAdd / MSub | element-wise add / subtract |
| `05` | MTranspose | transpose of src1 |
| `06` | MScale | src1 × element [0][0] of src2 |
| `07` | MScaleImm | src1 × 8-bit immediate in the src2 field |
| `10`–`13` | Iadd / Isub / Imult / Idiv | 16-bit unsigned integer arithmetic |
| `FF` | Stop | halt |

Matrices are 4×4 arrays of 16-bit elements packed into 256 bits, with element [i][j] at bits `16*(i*4+j) +: 16`. The non-square multiplies reuse that grid: a 4×2 operand is columns 0–1, a 2×4 operand is rows 0–1, and a 2×2 result sits in the top-left corner. The ALUs report Done, Overflow, Divide-by-zero and Bad-opcode in a status register and keep a sticky error register.

## Verification

`model/isa_model.py` is a Python reference model of the instruction set. On its own it reproduces every value in the instructor's expected-results check. `model/gen_tests.py` writes 43 tests from it:

- the course program
- one test per opcode, plus divide-by-zero
- directed tests for each bug found in v1
- MMult2 and MMult3
- every internal register as source and destination
- 25 random programs over random data (fixed seed)

`tb/tb_program.sv` loads each test's program and memory, runs it, and compares all 14 memory words and 4 internal registers against the model.

| | Icarus Verilog 12 | Verilator 5.020 | Latches inferred (execution unit) |
|---|---|---|---|
| v1 | 13 / 43 | does not compile | 13, plus a combinational loop |
| v2 | **43 / 43** | **43 / 43** | **0** |

```bash
scripts/run_tests.sh           # all tests (needs Python 3 and Icarus Verilog)
scripts/run_tests.sh random    # only tests whose name contains "random"
VERBOSE=1 scripts/run_tests.sh # print every mismatch
```

## What changed from v1 to v2

The v1 design passed the course's single test program, so its problems only show up with other programs:

1. **Register as second operand returned X.** The state that copies operand 2 off the bus overwrote it even when the operand came from an internal register. Operand 1 had the right check; operand 2 didn't.
2. **Scale-immediate ignored the immediate.** The ALU hard-coded ×8, and the execution unit never sent the immediate at all. The course program happens to scale by 8, so the check still passed.
3. **Not synthesizable.** The whole execution state machine, including the instruction counter, the current instruction and the internal registers, lived in one `always_comb` block. Synthesis turns that into latches, and `InstCount = InstCount + 1` becomes a combinational loop. Stop was implemented with `$stop`.
4. **Missing features.** MMult2 and MMult3 were not implemented, and overflow and divide-by-zero were not reported.

v2 rewrites the execution unit as a two-process state machine (`always_ff` for every register, `always_comb` with defaults for control), fixes both datapath bugs, adds the Done handshake and status reporting, and implements MMult2 and MMult3. See the commit history for each change.

## Synthesis

`rtl/pe_synth_top.sv` wraps the system with only a clock and reset, and `scripts/vivado_synth.tcl` runs out-of-context synthesis and implementation:

```
vivado -mode batch -source scripts/vivado_synth.tcl
```

Results for v2 on an Artix-7 (`xc7a35tcpg236-1`) with Vivado 2026.2, placed and routed. Full reports are in [`docs/synthesis/`](docs/synthesis/).

| Module | LUTs | Registers | DSP48 |
|---|---:|---:|---:|
| Execution unit | 2,534 | 1,577 | 0 |
| Matrix ALU | 1,552 | 1,100 | 80 |
| Main memory (14 × 256 bits) | 1,025 | 3,840 | 0 |
| Integer ALU | 323 | 71 | 1 |
| **Total** | **5,434 (26%)** | **6,622 (16%)** | **81 (90%)** |

**Timing:** a 100 MHz target is not met. The worst path is 36.3 ns (worst slack −26.3 ns), which puts the maximum clock at about **27 MHz**. That path is the integer ALU's single-cycle 16-bit divider, a chain of 92 logic levels from `src2` to `result`. The matrix multiply alone uses 80 of the part's 90 DSP slices because all 64 products are computed in parallel.

Because the execution unit already waits on the ALU's Done bit, the next step is to make the divider (and the matrix multiply) multi-cycle. That would raise the clock rate without touching the execution unit.

## Repository layout

| Path | Contents |
|---|---|
| `rtl/` | `Execution.sv`, `MatrixAlu.sv`, `IntegerAlu.sv` (mine); `Instruct.sv`, `MainMem.sv`, `Top.sv`, `testBench.sv` (course-provided, updated in v2); `params.vh`; `pe_synth_top.sv` |
| `tb/` | Self-checking testbench |
| `model/` | Python reference model and test generator |
| `scripts/` | Test runner and Vivado synthesis script |
| `docs/images/` | v1 simulation output |

## Credits

The instruction memory, main memory, top-level checker and clock/reset modules, along with the bus and instruction format, were provided by the course (Mark W. Welker). Thanks to Justin for debugging help on v1; ChatGPT was also used for troubleshooting on v1.

## Tools

SystemVerilog, Xilinx Vivado, Icarus Verilog, Verilator, Python.
