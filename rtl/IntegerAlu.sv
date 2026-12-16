// Townes Brown-Tomas
// Integer ALU: 16-bit unsigned add, subtract, multiply, divide on the low 16 bits
// of each operand. Same register map and status bits as the matrix ALU.
//
// v2 changes: operands load only on writes; overflow / borrow / divide-by-zero /
// unsupported-opcode reporting; bus driven only while read.
// v3 change: divide is a 16-cycle restoring divider (one quotient bit per
// clock) instead of a single-cycle combinational divider, which was the
// design's critical path. Done stays low until the quotient is ready; the
// execution unit already polls Done, so it needs no changes. Other
// operations are computed one clock after the opcode write.

module IntegerAlu(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input  logic         Clk, nReset, nRead, nWrite;
input  logic [15:0]  address;
inout  logic [255:0] DataBus;

logic [15:0]  src1, src2, result;
logic [3:0]   status, errors;
logic [255:0] DataOut;
logic         Selected;

// Restoring divider state
logic         dividing;
logic [4:0]   steps_left;
logic [15:0]  rem;        // partial remainder
logic [15:0]  quo;        // dividend shifting out, quotient shifting in

// Pending single-cycle operation
logic [7:0]   OpReg;
logic         Pending;

assign Selected = (address[15:12] == IntAlu);

// One divider step: shift the next dividend bit into the remainder, subtract
// the divisor if it fits, and shift the quotient bit in.
logic [16:0] rem_shift, rem_trial;
assign rem_shift = {rem, quo[15]};
assign rem_trial = rem_shift - {1'b0, src2};

always_ff @(negedge Clk or negedge nReset) begin
  if (!nReset) begin
    src1 <= '0; src2 <= '0; result <= '0;
    status <= '0; errors <= '0; DataOut <= '0;
    dividing <= 1'b0; steps_left <= '0; rem <= '0; quo <= '0;
    OpReg <= '0; Pending <= 1'b0;
  end
  else begin
    // Divider runs every clock while busy, whether or not the ALU is addressed.
    if (dividing) begin
      if (rem_trial[16]) begin                 // divisor did not fit
        rem <= rem_shift[15:0];
        quo <= {quo[14:0], 1'b0};
      end else begin
        rem <= rem_trial[15:0];
        quo <= {quo[14:0], 1'b1};
      end
      steps_left <= steps_left - 1'b1;
      if (steps_left == 5'd1) begin            // last step: publish the quotient
        dividing       <= 1'b0;
        result         <= {quo[14:0], ~rem_trial[16]};
        status[StDone] <= 1'b1;
      end
    end

    // v3: add/sub/mult/bad-opcode results are computed one clock after the
    // opcode write, from registered operands (same reason as the matrix ALU).
    if (Pending) begin
      logic [31:0] wide;
      logic ovf, bad;
      ovf = 0; bad = 0; wide = '0;
      case (OpReg)
        Iadd:  begin wide = 32'(src1) + 32'(src2); ovf = |wide[31:16]; end
        Isub:  begin wide = {16'b0, src1 - src2}; ovf = (src2 > src1); end  // borrow
        Imult: begin wide = 32'(src1) * 32'(src2); ovf = |wide[31:16]; end
        default: bad = 1;
      endcase
      result  <= wide[15:0];
      status  <= {bad, 1'b0, ovf, 1'b1};
      errors  <= errors | {bad, 1'b0, ovf, 1'b0};
      Pending <= 1'b0;
    end

    if (Selected && !nWrite) begin
      case (address[11:0])
        ALU_Source1: begin src1 <= DataBus[15:0]; status[StDone] <= 1'b0; end
        ALU_Source2: begin src2 <= DataBus[15:0]; status[StDone] <= 1'b0; end
        AluStatusIn: begin
          status <= 4'b0000;                     // Done low until finished
          if (DataBus[7:0] == Idiv) begin
            if (src2 == 0) begin                 // divide by zero: result 0, flagged
              result <= '0;
              status <= {1'b0, 1'b1, 1'b0, 1'b1};
              errors <= errors | 4'b0100;
            end else begin                       // start the 16-cycle divider
              dividing   <= 1'b1;
              steps_left <= 5'd16;
              rem        <= '0;
              quo        <= src1;
            end
          end else begin
            OpReg   <= DataBus[7:0];
            Pending <= 1'b1;
          end
        end
        default: ;
      endcase
    end

    if (Selected && !nRead) begin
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
