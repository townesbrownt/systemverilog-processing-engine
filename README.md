# SystemVerilog Processing Engine

A modular processing engine written in SystemVerilog for Digital System Design using HDL (Texas State University, Spring 2026): instruction ROM, register file, an execution-control state machine, a shared 256-bit data bus, and execution units for integer arithmetic and 4×4 matrix operations. Verified with self-written testbenches in Vivado simulation.

<!-- TODO: block diagram  ->  docs/images/block-diagram.png -->

## Architecture

| Module | Role |
| --- | --- |
| `instruction_rom` | <!-- TODO --> |
| `execution_control` | FSM that fetches and decodes instructions, coordinates memory transfers and sequences arithmetic over the shared bus |
| `int_alu` | <!-- TODO: supported ops --> |
| `matrix_unit` | 4×4 matrix <!-- TODO: add / multiply / transpose? --> |
| `top` | <!-- TODO --> |

## Instruction set

<!-- TODO: opcode table -->

## Verification

Testbenches in `tb/` drive <!-- TODO --> and the waveforms below confirm <!-- TODO -->.

<!-- TODO: annotated waveform  ->  docs/images/waveform.png -->

## Run it

Open `vivado/<project>.xpr` in Vivado <!-- TODO: version -->, or add `rtl/` and `tb/` to a new project, set `tb_top` as the simulation top and run behavioral simulation.

## Tools

SystemVerilog, Xilinx Vivado (simulation, waveform analysis).
