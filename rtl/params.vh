// Shared parameters for the processing engine.

// Bus address map: address[15:12] selects the unit, address[11:0] the register/word inside it.
parameter MainMemEn  = 0;
parameter RegisterEn = 1;   // operand prefix for execution-unit internal registers
parameter InstrMemEn = 2;
parameter AluEn      = 3;
parameter ExecuteEn  = 4;
parameter IntAlu     = 5;
parameter IdleUnit   = 4'hF; // address the execution unit drives when not using the bus

// ALU register map (same for the matrix and integer ALUs)
parameter AluStatusIn  = 0;  // write: opcode, starts the operation
parameter AluStatusOut = 1;  // read:  status word (bits below)
parameter ALU_Source1  = 2;  // write: first operand
parameter ALU_Source2  = 3;  // write: second operand (or immediate in bits [15:0])
parameter ALU_Result   = 4;  // read:  result
parameter Overflow_err = 5;  // read:  sticky error bits since reset

// ALU status bits
parameter StDone     = 0;    // result is valid for the last opcode written
parameter StOverflow = 1;    // a 16-bit result (or any matrix element) wrapped
parameter StDivZero  = 2;    // integer divide by zero (result forced to 0)
parameter StBadOp    = 3;    // opcode not supported by this ALU (result 0)

// Opcodes
parameter MMult1     = 8'h00; // 4x4 * 4x4
parameter MMult2     = 8'h01; // 4x2 * 2x4 -> 4x4 (not implemented yet)
parameter MMult3     = 8'h02; // 2x4 * 4x2 -> 2x2 (not implemented yet)
parameter MAdd       = 8'h03;
parameter MSub       = 8'h04;
parameter MTranspose = 8'h05;
parameter MScale     = 8'h06; // scale by element [0][0] of source 2
parameter MScaleImm  = 8'h07; // scale by the 8-bit immediate in the src2 field
parameter Iadd       = 8'h10;
parameter Isub       = 8'h11;
parameter Imult      = 8'h12;
parameter Idiv       = 8'h13;
parameter Stop       = 8'hFF;

// Course test program: opcode :: dest :: src1 :: src2
parameter Instruct1  = 32'h03_02_00_01; // mem2  = mem0 + mem1
parameter Instruct2  = 32'h06_03_00_0a; // mem3  = mem0 scaled by mem10
parameter Instruct3  = 32'h10_10_0a_0b; // reg0  = mem10 + mem11 (integer)
parameter Instruct4  = 32'h04_04_03_00; // mem4  = mem3 - mem0
parameter Instruct5  = 32'h05_05_02_00; // mem5  = transpose(mem2)
parameter Instruct6  = 32'h07_11_03_08; // reg1  = mem3 scaled by immediate 8
parameter Instruct7  = 32'h00_06_04_05; // mem6  = mem4 * mem5 (4x4)
parameter Instruct8  = 32'h12_0a_01_00; // mem10 = mem1 * mem0 (integer)
parameter Instruct9  = 32'h11_12_0a_01; // reg2  = mem10 - mem1 (integer)
parameter Instruct10 = 32'h13_0c_12_0a; // mem12 = reg2 / mem10 (integer)
parameter Instruct11 = 32'hFF_00_00_00; // stop
