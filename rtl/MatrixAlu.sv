// Townes Brown-Tomas
// Matrix ALU: 4x4 matrices of 16-bit elements, element [i][j] at bits 16*(i*4+j) +: 16.
//
// Register map (address[11:0]) - see params.vh:
//   ALU_Source1 / ALU_Source2  write operands
//   AluStatusIn                write opcode; the operation completes on that clock edge
//   AluStatusOut               read status {BadOp, DivZero, Overflow, Done}
//   ALU_Result                 read result
//   Overflow_err               read error bits accumulated since reset
//
// v2 changes: operands load only on writes; scale-immediate uses source 2 [0][0]
// (the execution unit sends the immediate there); MMult2 / MMult3 implemented;
// overflow and unsupported-opcode reporting; bus driven only while read.
// v3 change: the result is computed one clock after the opcode is written
// (Done low in between), taking the bus out of the arithmetic timing path.

module MatrixAlu(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input  logic         Clk, nReset, nRead, nWrite;
input  logic [15:0]  address;
inout  logic [255:0] DataBus;

logic [255:0] A, B, R;          // source 1, source 2, result (packed 4x4)
logic [3:0]   status, errors;
logic [255:0] DataOut;
logic         Selected;

assign Selected = (address[15:12] == AluEn);

function automatic logic [15:0] el(input logic [255:0] m, input integer i, input integer j);
  el = m[16*(i*4+j) +: 16];
endfunction

// One operation. Returns {bad, ovf, result[255:0]}; ovf is set if any element
// needed more than 16 bits.
function automatic logic [257:0] compute(input logic [7:0] op, input logic [255:0] a, input logic [255:0] b);
  logic [255:0] r;
  logic [33:0]  acc;
  logic         ovf, bad;
  integer rows, inner, cols;
  r = '0; ovf = 0; bad = 0;
  case (op)
    MMult1, MMult2, MMult3: begin
      rows  = (op == MMult3) ? 2 : 4;
      inner = (op == MMult2) ? 2 : 4;
      cols  = (op == MMult3) ? 2 : 4;
      for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
          if (i < rows && j < cols) begin
            acc = '0;
            for (int k = 0; k < 4; k++)
              if (k < inner) acc = acc + 34'(el(a, i, k)) * 34'(el(b, k, j));
            r[16*(i*4+j) +: 16] = acc[15:0];
            ovf = ovf | (|acc[33:16]);
          end
    end
    MAdd, MSub, MTranspose, MScale, MScaleImm: begin
      for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) begin
          case (op)
            MAdd:       acc = 34'(el(a, i, j)) + 34'(el(b, i, j));
            MSub:       acc = {18'b0, el(a, i, j)} - {18'b0, el(b, i, j)};
            MTranspose: acc = {18'b0, el(a, j, i)};
            default:    acc = 34'(el(a, i, j)) * 34'(el(b, 0, 0));   // MScale and MScaleImm
          endcase
          r[16*(i*4+j) +: 16] = acc[15:0];
          ovf = ovf | (|acc[33:16]);
        end
    end
    default: bad = 1;
  endcase
  compute = {bad, ovf, r};
endfunction

// v3: the opcode write only latches the opcode. The operation is computed on
// the next falling edge from registered operands, so the arithmetic gets a
// full clock period and the bus/decode logic is not in its path.
logic [7:0] OpReg;
logic       Pending;

always_ff @(negedge Clk or negedge nReset) begin
  if (!nReset) begin
    A <= '0; B <= '0; R <= '0; OpReg <= '0; Pending <= 1'b0;
    status <= '0; errors <= '0; DataOut <= '0;
  end
  else begin
    if (Pending) begin
      logic [257:0] out;
      out = compute(OpReg, A, B);
      R       <= out[255:0];
      status  <= {out[257], 1'b0, out[256], 1'b1};
      errors  <= errors | {out[257], 1'b0, out[256], 1'b0};
      Pending <= 1'b0;
    end

    if (Selected && !nWrite) begin
      case (address[11:0])
        ALU_Source1: begin A <= DataBus; status[StDone] <= 1'b0; end
        ALU_Source2: begin B <= DataBus; status[StDone] <= 1'b0; end
        AluStatusIn: begin
          OpReg   <= DataBus[7:0];
          Pending <= 1'b1;
          status  <= 4'b0000;        // Done low until the result is computed
        end
        default: ;
      endcase
    end

    if (Selected && !nRead) begin
      case (address[11:0])
        ALU_Result:   DataOut <= R;
        AluStatusOut: DataOut <= {252'b0, status};
        Overflow_err: DataOut <= {252'b0, errors};
        default:      DataOut <= '0;
      endcase
    end
  end
end

assign DataBus = (Selected && !nRead) ? DataOut : 256'bz;

endmodule
