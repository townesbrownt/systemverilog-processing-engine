// Townes Brown-Tomas
// Integer ALU: 16-bit unsigned add, subtract, multiply, divide on the low 16 bits
// of each operand. Same register map and status bits as the matrix ALU.
//
// v2 changes: operands load only on writes; overflow / borrow / divide-by-zero /
// unsupported-opcode reporting; bus driven only while read.

module IntegerAlu(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input  logic         Clk, nReset, nRead, nWrite;
input  logic [15:0]  address;
inout  logic [255:0] DataBus;

logic [15:0]  src1, src2, result;
logic [3:0]   status, errors;
logic [255:0] DataOut;
logic         Selected;

assign Selected = (address[15:12] == IntAlu);

always_ff @(negedge Clk or negedge nReset) begin
  if (!nReset) begin
    src1 <= '0; src2 <= '0; result <= '0;
    status <= '0; errors <= '0; DataOut <= '0;
  end
  else if (Selected) begin
    if (!nWrite) begin
      case (address[11:0])
        ALU_Source1: begin src1 <= DataBus[15:0]; status[StDone] <= 1'b0; end
        ALU_Source2: begin src2 <= DataBus[15:0]; status[StDone] <= 1'b0; end
        AluStatusIn: begin
          logic [31:0] wide;
          logic ovf, dz, bad;
          ovf = 0; dz = 0; bad = 0; wide = '0;
          case (DataBus[7:0])
            Iadd:  begin wide = 32'(src1) + 32'(src2); ovf = |wide[31:16]; end
            Isub:  begin wide = {16'b0, src1 - src2}; ovf = (src2 > src1); end  // borrow
            Imult: begin wide = 32'(src1) * 32'(src2); ovf = |wide[31:16]; end
            Idiv:  if (src2 == 0) dz = 1; else wide = {16'b0, src1 / src2};
            default: bad = 1;
          endcase
          result <= wide[15:0];
          status <= {bad, dz, ovf, 1'b1};
          errors <= errors | {bad, dz, ovf, 1'b0};
        end
        default: ;
      endcase
    end
    if (!nRead) begin
      case (address[11:0])
        ALU_Result:   DataOut <= {240'b0, result};
        AluStatusOut: DataOut <= {252'b0, status};
        Overflow_err: DataOut <= {252'b0, errors};
        default:      DataOut <= '0;
      endcase
    end
  end
end

assign DataBus = (Selected && !nRead) ? DataOut : 256'bz;

endmodule
