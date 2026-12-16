// Townes Brown-Tomas



module IntegerAlu(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input logic Clk, nReset;
input logic nRead, nWrite;
input logic [15:0] address;
inout logic [255:0] DataBus;

logic ItsMe;
logic [15:0] src1, src2, result;
logic [7:0] OpC;
logic [255:0] DataOut;

// Internal state tracking
logic [15:0] alu_status;

always_ff @(negedge Clk or negedge nReset) begin
    if (!nReset) begin
        ItsMe = 0;
        src1 = 16'b0;
        src2 = 16'b0;           //reset sets all internal states to 0
        result = 16'b0;
        OpC = 8'b0;
        DataOut = 256'b0;
        alu_status = 16'b0;
    end else begin
        if (address[15:12] == IntAlu) begin     //when talking to integer ALU
            ItsMe = 1;

            case (address[11:0])       
                ALU_Source1: begin      //write bus to source1
                    if (!nWrite) begin
                        src1 = DataBus[15:0];
                    end
                end
                ALU_Source2: begin      //write bus to source2
                    if (!nWrite) begin
                        src2 = DataBus[15:0];
                    end
                end
                AluStatusIn: begin
                    if (!nWrite) begin
                        OpC = DataBus[7:0];         //read opcode
                                                     // Perform opcode
                        case (DataBus[7:0])
                            Iadd: result = src1 + src2; //add
                            Isub: result = src1 - src2; //sub
                            Imult: result = src1 * src2;//multiply
                            Idiv: result = (src2 != 0) ? src1 / src2 : 16'b0; ///first check if source 2 is 0 if not divide.
                            default: result = 16'b0;    //otherwise result 0
                        endcase
                        alu_status = 16'h0001; // alu ready
                    end
                end
                ALU_Result: begin
                    if (nRead && nWrite) begin  //result in the lower 16 bits and rest is 0
                        DataOut = {240'b0, result};
                    end
                end
                AluStatusOut: begin
                    if (nRead && nWrite) begin
                        DataOut = {240'b0, alu_status}; //lower 16 bits result and rest 0
                        alu_status = 16'h0000; // clear after read
                    end
                end
                default: begin
                    //nothing
                end
            endcase

        end else begin
            ItsMe = 0;
        end
    end
end

assign DataBus = (ItsMe && nWrite && nRead) ? DataOut : 256'bz;


endmodule
