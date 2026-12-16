// Self-checking testbench: runs any program against the RTL and compares the
// final main memory and internal registers with the Python reference model.
//
// Usage (see scripts/run_tests.sh):  vvp sim +TEST=tests/<name>
// Each test directory holds hex files written by model/gen_tests.py:
//   prog.hex      up to 13 instruction words, ending in FF000000
//   mem_init.hex  14 x 256-bit initial memory words
//   exp_mem.hex   14 x 256-bit expected memory words
//   exp_reg.hex    4 x 256-bit expected internal registers
//
// Interface contract the RTL must keep (v1 and v2):
//   U1.InstructMemory[], U2.MainMemory[], U3.InternalReg[]

`timescale 1ns/1ps

module tb_program;

  wire [255:0] DataBus;
  logic nRead, nWrite, nReset, Clk;
  logic [15:0] address;

  InstructionMemory U1 (Clk, DataBus[31:0], address, nRead, nReset);
  MainMemory        U2 (Clk, DataBus, address, nRead, nWrite, nReset);
  Execution         U3 (Clk, DataBus, address, nRead, nWrite, nReset);
  MatrixAlu         U4 (Clk, DataBus, address, nRead, nWrite, nReset);
  IntegerAlu        U5 (Clk, DataBus, address, nRead, nWrite, nReset);

  localparam int MEM_WORDS = 14, NUM_REGS = 4, MAX_INST = 13;
  localparam logic [31:0] STOP = 32'hFF00_0000;

  logic [31:0]  prog    [MAX_INST];
  logic [255:0] mem_init[MEM_WORDS];
  logic [255:0] exp_mem [MEM_WORDS];
  logic [255:0] exp_reg [NUM_REGS];
  string test;
  bit done = 0;
  int errors = 0;

  initial begin
    if (!$value$plusargs("TEST=%s", test)) $fatal(1, "missing +TEST=<dir>");
    foreach (prog[i]) prog[i] = STOP;
    $readmemh({test, "/prog.hex"},     prog);
    $readmemh({test, "/mem_init.hex"}, mem_init);
    $readmemh({test, "/exp_mem.hex"},  exp_mem);
    $readmemh({test, "/exp_reg.hex"},  exp_reg);

    // Hold reset across one full clock so every unit resets, then load the
    // test's program and data over the course defaults while reset is still
    // low. Release reset just after a rising edge so the first bus cycle is a
    // full clock period (rising edge -> falling edge -> rising edge).
    Clk = 0; nReset = 1;
    #1  nReset = 0;      // t=1
    #11 foreach (prog[i])     U1.InstructMemory[i] = prog[i];   // t=12
        foreach (mem_init[i]) U2.MainMemory[i]     = mem_init[i];
    #4  nReset = 1;      // t=16, just after the rising edge at t=15
  end

  always #5 Clk = ~Clk;

  task automatic check();
    foreach (exp_mem[i])
      if (U2.MainMemory[i] !== exp_mem[i]) begin
        errors++;
        $display("  mem[%0d]  got %h\n          want %h", i, U2.MainMemory[i], exp_mem[i]);
      end
    foreach (exp_reg[i])
      if (U3.InternalReg[i] !== exp_reg[i]) begin
        errors++;
        $display("  reg[%0d]  got %h\n          want %h", i, U3.InternalReg[i], exp_reg[i]);
      end
    if (errors == 0) $display("TEST PASS %s", test);
    else             $display("TEST FAIL %s (%0d mismatches)", test, errors);
  endtask

  // The Stop instruction appearing on the bus marks the end of the program
  // (same convention as the course top module). Check just after it appears,
  // before v1's $stop can end the simulation.
  always @(DataBus[31:0])
    if (!done && nReset && address[15:12] == 4'd2 && DataBus[31:0] === STOP) begin
      done = 1;
      #1 check();
      $finish;
    end

  initial begin
    #200000;
    $display("TEST FAIL %s (timeout: Stop never fetched)", test);
    $finish;
  end

endmodule
