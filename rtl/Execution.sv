// Townes Brown-Tomas
// Execution unit (v2): fetches each instruction, moves its operands to the
// right ALU over the shared bus, starts the ALU, waits for it to finish, and
// writes the result back to main memory or an internal register.
//
// Structure: one clocked block holds every register; one combinational block
// decides the next state and drives the bus control signals. Nothing in the
// combinational block remembers anything between clocks, so it synthesizes
// to plain logic (no latches).
//
// Bus timing (v2):  this unit changes address/nRead/nWrite on the RISING edge.
// Memories and ALUs act on the FALLING edge. A unit drives read data only
// while it is addressed and nRead = 0, and this unit captures that data on
// the NEXT rising edge.

module Execution(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input  logic         Clk, nReset;
output logic [15:0]  address;
output logic         nRead, nWrite;
inout  logic [255:0] DataBus;

// ---------------------------------------------------------------------------
// States: one bus transaction (or one decision) per state.
// ---------------------------------------------------------------------------
typedef enum logic [3:0] {
  Fetch,       // read instruction memory at PC
  Decode,      // Stop? -> Halt, else start on the operands
  Src1,        // get operand 1 (from memory over the bus, or an internal register)
  WrSrc1,      // write operand 1 to ALU_Source1
  Src2,        // get operand 2 (memory, internal register, or the immediate)
  WrSrc2,      // write operand 2 to ALU_Source2
  Start,       // write the opcode to AluStatusIn (starts the operation)
  WaitDone,    // read AluStatusOut until the Done bit is set
  ReadResult,  // read ALU_Result
  WriteBack,   // store the result in memory or an internal register
  Halt         // Stop instruction reached; stay here
} state_t;

state_t state, next;

// ---------------------------------------------------------------------------
// Registers (all written ONLY in the always_ff block below)
// ---------------------------------------------------------------------------
logic [255:0] InternalReg [4];   // name kept for the testbenches
logic [31:0]  IntInst;           // current instruction
logic [3:0]   PC;                // instruction counter (13 instructions max)
logic [255:0] Operand;           // operand on its way to the ALU
logic [255:0] Result;            // result on its way to its destination
logic [3:0]   ErrFlags;          // sticky ALU error bits (see params.vh)

// Instruction fields: opcode :: dest :: src1 :: src2
// For dest/src: high nibble 0 = main memory, 1 = internal register; low nibble = index.
wire [7:0] OpC  = IntInst[31:24];
wire [7:0] Dest = IntInst[23:16];
wire [7:0] S1   = IntInst[15:8];
wire [7:0] S2   = IntInst[7:0];

wire S1IsReg   = (S1[7:4]   == RegisterEn);
wire S2IsReg   = (S2[7:4]   == RegisterEn);
wire DestIsReg = (Dest[7:4] == RegisterEn);
wire S2IsImm   = (OpC == MScaleImm);        // src2 byte is the immediate

// Which ALU this instruction uses: opcodes 0x1_ go to the integer ALU.
wire [3:0] Alu = (OpC[7:4] == 4'h1) ? 4'(IntAlu) : 4'(AluEn);

logic drive;   // set by the combinational block when this unit drives DataBus

// ---------------------------------------------------------------------------
// Clocked block: reset, state register, and every register update
// ---------------------------------------------------------------------------
always_ff @(posedge Clk or negedge nReset) begin
  if (!nReset) begin
    state    <= Fetch;
    PC       <= '0;
    IntInst  <= '0;
    Operand  <= '0;
    Result   <= '0;
    ErrFlags <= '0;
    for (int i = 0; i < 4; i++) InternalReg[i] <= '0;
  end
  else begin
    state <= next;

    // Capture data at the end of the state that requested it.
    case (state)
      Fetch: begin
        IntInst <= DataBus[31:0];
        PC      <= PC + 1'b1;
      end
      Src1:
        Operand <= S1IsReg ? InternalReg[S1[1:0]] : DataBus;
      Src2:
        Operand <= S2IsImm ? {248'b0, S2}            // v1 bug: immediate never sent
                 : S2IsReg ? InternalReg[S2[1:0]]    // v1 bug: register operand lost
                 :           DataBus;
      WaitDone:
        if (DataBus[StDone]) ErrFlags <= ErrFlags | DataBus[3:0];
      ReadResult:
        Result <= DataBus;
      WriteBack:
        if (DestIsReg) InternalReg[Dest[1:0]] <= Result;
      default: ;
    endcase
  end
end

// ---------------------------------------------------------------------------
// Combinational block: next state and bus control
// ---------------------------------------------------------------------------
always_comb begin
  // Defaults: stay in this state, bus idle. Every signal gets a value on
  // every path, so no latches.
  next    = state;
  address = {IdleUnit, 12'h000};
  nRead   = 1'b1;
  nWrite  = 1'b1;
  drive   = 1'b0;

  case (state)
    Fetch: begin
      address = {4'(InstrMemEn), 8'h00, PC};
      nRead   = 1'b0;
      next    = Decode;
    end

    Decode:
      if (OpC == Stop) next = Halt;
      else             next = Src1;

    Src1: begin
      if (!S1IsReg) begin                       // memory operand: read it
        address = {S1[7:4], 8'h00, S1[3:0]};
        nRead   = 1'b0;
      end
      next = WrSrc1;
    end

    WrSrc1: begin
      address = {Alu, 12'(ALU_Source1)};
      nWrite  = 1'b0;
      drive   = 1'b1;
      next    = Src2;
    end

    Src2: begin
      if (!S2IsImm && !S2IsReg) begin           // memory operand: read it
        address = {S2[7:4], 8'h00, S2[3:0]};
        nRead   = 1'b0;
      end
      next = WrSrc2;
    end

    WrSrc2: begin
      address = {Alu, 12'(ALU_Source2)};
      nWrite  = 1'b0;
      drive   = 1'b1;
      next    = Start;
    end

    Start: begin                                // write the opcode
      address = {Alu, 12'(AluStatusIn)};
      nWrite  = 1'b0;
      drive   = 1'b1;
      next    = WaitDone;
    end

    WaitDone: begin                             // poll status until Done
      address = {Alu, 12'(AluStatusOut)};
      nRead   = 1'b0;
      if (DataBus[StDone]) next = ReadResult;
    end

    ReadResult: begin
      address = {Alu, 12'(ALU_Result)};
      nRead   = 1'b0;
      next    = WriteBack;
    end

    WriteBack: begin
      if (!DestIsReg) begin                     // memory destination: write it
        address = {Dest[7:4], 8'h00, Dest[3:0]};
        nWrite  = 1'b0;
        drive   = 1'b1;
      end
      next = Fetch;
    end

    Halt: ;                                     // stay here until reset

    default: next = Fetch;
  endcase
end

// ---------------------------------------------------------------------------
// Drive the bus only when writing
// ---------------------------------------------------------------------------
assign DataBus = !drive              ? 256'bz
               : (state == Start)     ? {248'b0, OpC}
               : (state == WriteBack) ? Result
               :                        Operand;

endmodule
