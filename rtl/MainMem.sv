// Main memory: 14 x 256-bit words. Based on the course-provided module by Mark W. Welker.
// v2: drives the bus only while addressed with nRead low; nonblocking writes.

module MainMemory(Clk, Dataout, address, nRead, nWrite, nReset);

`include "params.vh"

input  logic         nRead, nWrite, nReset, Clk;
input  logic [15:0]  address;
inout  logic [255:0] Dataout;

logic [255:0] MainMemory[14];
logic [255:0] MemToOutput;
logic         Selected;

assign Selected = (address[15:12] == MainMemEn);

always_ff @(negedge Clk or negedge nReset) begin
  if (!nReset) begin
    MainMemory[0]  <= 256'h0009_0006_0008_000d_0008_0003_0005_0009_000B_0009_0010_0007_000c_0005_000e_0006;
    MainMemory[1]  <= 256'h0007_0005_0007_0009_000c_0008_000e_0007_0010_0009_000f_0008_000c_0007_0009_0006;
    for (int i = 2; i < 14; i++) MainMemory[i] <= '0;
    MainMemory[10] <= 256'h7;
    MainMemory[11] <= 256'hc;
    MemToOutput    <= '0;
  end
  else if (Selected) begin
    if (!nRead)  MemToOutput                <= MainMemory[address[3:0]];
    if (!nWrite) MainMemory[address[3:0]]   <= Dataout;
  end
end

assign Dataout = (Selected && !nRead) ? MemToOutput : 256'bz;

endmodule
