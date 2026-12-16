//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/17/2025 11:50:31 AM
// Design Name: 
// Module Name: Execution
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

// Townes Brown-Tomas

module Execution(Clk,DataBus, address, nRead,nWrite, nReset);

`include "params.vh"

input logic Clk, nReset;

output logic [15:0] address;
output logic nRead, nWrite;

inout logic [255:0] DataBus;

logic ItsMe;
logic [255:0] InternalReg [3:0];        //temporary registers
logic [255:0] DataOut;                  //data to be sent to bus
logic [31:0] IntInst;                   //register to hold instructions
logic [15:0] InstCount;                 //instruction coutner
logic [7:0] OpC;                        //opcode from instructions

enum {Reset, GetInst, SaveInst, Src1Mem, Src1ALU, ALUWrSrc1, Passive1, 
      Src2Mem, Src2ALU, ALUWrSrc2, Passive2, OpALU, ALUStart, ResultExec, ALUWait,      //required states
      ExecMem, ResultPass} state, nextst;

always_ff @(posedge Clk or negedge nReset) begin            //reset state or move onto the next state
    if(!nReset)
        state = Reset;
    else
        state = nextst;
end


always_comb begin
    case(state)
        Reset : begin                   //reset all values to 0 and move to GetInst
            DataOut = 256'h0;
            ItsMe = 0;
            InternalReg[0] = 'h0;
            InternalReg[1] = 'h0;
            InternalReg[2] = 'h0;
            InternalReg[3] = 'h0;
            IntInst = 'h0;
            nRead = 1;
            nWrite = 1;
            InstCount = 0;
                address = 'h0;
                OpC = 'h00;
                nextst = GetInst;
            end
            
        GetInst : begin                     //get the instructions from address
            address [15:12] = InstrMemEn;
            address [11:0] = InstCount [11:0];
            nRead = 0;
            nextst = SaveInst;    
            end
        
        SaveInst : begin                    //save the instructions in IntInst
            nRead = 1;                      //check to see if its the stop code
            IntInst = DataBus[31:0];
            InstCount = InstCount+1;
            if ( IntInst [31:24] == 'hFF) $stop;
            else nextst = Src1Mem;
            end

        Src1Mem : begin
            OpC = IntInst [31:24];                  //if source is internal register place in the location 
            nextst = Src1ALU;                       //else set memory read.
            if (IntInst[15:12] == 'h1) begin
                address [15:12] = ExecuteEn;
                address [11:0] = IntInst[11:8];
                DataOut = InternalReg[IntInst[11:8]];
                end
            else begin
                address[15:12] = IntInst[15:12];
                address[11:0] = IntInst[11:8];
                nRead = 0;
            end
            end
            
        Src1ALU : begin                                 //if capture data from bus
            nextst = ALUWrSrc1;                         //prep nWrite for Alu
            nWrite = 0;
            nRead = 1;
            ItsMe = 1;
            if (IntInst[15:12] != 'h1) begin
                DataOut = DataBus;
            end
            end
            
        ALUWrSrc1 : begin
            nRead = 1;
            nextst = Passive1;                  //write to Alu
            if (IntInst [31:28] == 'h1) begin
                address[15:12] = IntAlu;
                address[11:0] = ALU_Source1;
            end
            else begin
                address[15:12] = AluEn;
                address[11:0] = ALU_Source1;
            end
            end

        Passive1 : begin                //transition state disable write and move to source 2
            ItsMe = 0;
            nWrite = 1;
            address[11:0] = ALU_Source2;
            nextst = Src2Mem;
            end
            
        Src2Mem : begin                 //internal or memory fetch
            OpC = IntInst [31:24];
            nextst = Src2ALU;
            if (IntInst[7:4] == 'h1) begin
                address [15:12] = ExecuteEn;
                address [11:0] = IntInst[3:0];
                DataOut = InternalReg[IntInst[3:0]];
                end
            else begin
                address[15:12] = IntInst[7:4];
                address[11:0] = IntInst[7:0];
                nRead = 0;
            end
            end
            
        Src2ALU : begin             //if opcode isnt scale immediate read from memory
            nextst = ALUWrSrc2;
            address[15:12] = ExecuteEn;
            nWrite = 0;
            nRead = 1;
            ItsMe = 1;
            if (OpC [3:0] != MScaleImm) begin
                DataOut = DataBus;
            end
            end
            
        ALUWrSrc2 : begin           //second source to Alu
            nRead = 1;
            nextst = Passive2;
            if (IntInst [31:28] == 'h1) begin
                address[15:12] = IntAlu;
                address[11:0] = ALU_Source2;
            end
            else begin
                address[15:12] = AluEn;
                address[11:0] = ALU_Source2;
            end
            end

        Passive2 : begin            //wait and move to Alu opcode
            ItsMe = 0;
            nWrite = 1;
            address[15:12] = ExecuteEn;
            address[11:0] = AluStatusIn;
            nextst = OpALU;
            end
            
        OpALU : begin                       //set OpC drive Alu
            ItsMe = 1;
            DataOut = OpC;
            nWrite = 0;
            address [11:0] = AluStatusIn;
            nextst = ALUStart;
            if ( IntInst[31:28] == 'h1) 
                address[15:12] = IntAlu;
            else
                address [15:12] = AluEn;
        end
        
        ALUStart: begin         //init alu
            address[15:12] = (IntInst[31:28] == 4'h1) ? IntAlu : AluEn;
            address[11:0] = AluStatusOut;
            nWrite = 1;
            ItsMe = 0;
            nextst = ALUWait;
        end

        ALUWait: begin          //wait and read alu
            address[15:12] = (IntInst[31:28] == 4'h1) ? IntAlu : AluEn;
            address[11:0] = ALU_Result;
            //nRead = 0;
            nextst = ResultExec;
        end

        ResultExec: begin       //write result to memory or register
            address[15:12] = (IntInst[31:28] == 4'h1) ? IntAlu : AluEn;
            address[11:0] = ALU_Result;
            //nRead = 0;
            nextst = ExecMem;
        end

        ExecMem: begin         //if dest is internal reg store there if not write to memory
            nRead = 1;
            if (IntInst[23:20] == 4'h1) begin
                InternalReg[IntInst[19:16]] = DataBus;
                nextst = GetInst;
            end else begin
                address[15:12] = IntInst[23:20];
                address[11:0] = IntInst[19:16];
                DataOut = DataBus;
                ItsMe = 1;
                nWrite = 0;
                nextst = ResultPass;
            end
        end

        ResultPass: begin       //finish memory write 
            nWrite = 1;
            nRead = 0;
            nextst = GetInst;
        end
        
        default : begin
            nextst = Reset;
            end
    endcase
end

assign DataBus = (ItsMe && nRead && !nWrite) ? DataOut : 256'bz;

endmodule

