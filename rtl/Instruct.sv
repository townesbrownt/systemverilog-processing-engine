// Instruction memory (ROM). Based on the course-provided module by Mark W. Welker.
// v2: drives the bus only while addressed with nRead low; nonblocking assignments.

module InstructionMemory(Clk, Dataout, address, nRead, nReset);

`include "params.vh"

input  logic        nRead, nReset, Clk;
input  logic [15:0] address;
inout  logic [31:0] Dataout;

logic [31:0] InstructMemory[13];
logic [31:0] InstToOutput;
logic        ItsMe;

assign ItsMe = (address[15:12] == InstrMemEn) && !nRead;

always_ff @(negedge Clk or negedge nReset)
  if (!nReset)    InstToOutput <= '0;
  else if (ItsMe) InstToOutput <= InstructMemory[address[3:0]];

// Program contents (ROM initial values; the test bench may overwrite them)
initial begin
  InstructMemory[0]  = Instruct1;
  InstructMemory[1]  = Instruct2;
  InstructMemory[2]  = Instruct3;
  InstructMemory[3]  = Instruct4;
  InstructMemory[4]  = Instruct5;
  InstructMemory[5]  = Instruct6;
  InstructMemory[6]  = Instruct7;
  InstructMemory[7]  = Instruct8;
  InstructMemory[8]  = Instruct9;
  InstructMemory[9]  = Instruct10;
  InstructMemory[10] = Instruct11;
  InstructMemory[11] = Instruct11;
  InstructMemory[12] = Instruct11;
end

assign Dataout = ItsMe ? InstToOutput : 32'bz;

endmodule
