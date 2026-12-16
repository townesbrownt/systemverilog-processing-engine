// Synthesis wrapper: the full processing engine with only clock and reset as
// inputs. The course Top.sv is simulation-only ($display, hierarchical checks),
// so this wrapper gives Vivado a real top level. The registered bus signature
// output keeps synthesis from optimizing the design away.

module pe_synth_top (
  input  logic        Clk,
  input  logic        nReset,
  output logic [15:0] BusSignature
);

wire  [255:0] DataBus;
logic [15:0]  address;
logic         nRead, nWrite;

InstructionMemory U1 (Clk, DataBus[31:0], address, nRead, nReset);
MainMemory        U2 (Clk, DataBus, address, nRead, nWrite, nReset);
Execution         U3 (Clk, DataBus, address, nRead, nWrite, nReset);
MatrixAlu         U4 (Clk, DataBus, address, nRead, nWrite, nReset);
IntegerAlu        U5 (Clk, DataBus, address, nRead, nWrite, nReset);

always_ff @(posedge Clk or negedge nReset) begin
  if (!nReset) BusSignature <= '0;
  else begin
    logic [15:0] fold;
    fold = address;
    for (int i = 0; i < 16; i++) fold = fold ^ DataBus[16*i +: 16];
    BusSignature <= fold;
  end
end

endmodule
