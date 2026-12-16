// Townes Brown-Tomas


module MatrixAlu(Clk, DataBus, address, nRead, nWrite, nReset);

`include "params.vh"

input logic Clk, nReset;
input logic nRead, nWrite;
input logic [15:0] address;
inout logic [255:0] DataBus;

logic [15:0] matrix1 [3:0][3:0];
logic [15:0] matrix2 [3:0][3:0];
logic [15:0] result  [3:0][3:0];
logic [15:0] immediate;             //for immediate scale
logic [7:0] opcode;                 //opcode
logic [255:0] DataOut;              //data to bus
logic ItsMe;                        //marker

always_ff @(negedge Clk or negedge nReset) begin        //asynch reset
    if (!nReset) begin
        ItsMe = 0;              //on reset clear output to 0
        DataOut = 256'b0;
    end else if (address[15:12] == AluEn) begin     //when talking to Alu
        ItsMe = 1;

        case (address[11:0])            //get matrixes from DataBus hwen ALU is started
            ALU_Source1: begin
                for (int i = 0; i < 4; i++)
                    for (int j = 0; j < 4; j++)             //load matrices from bus into matrix 1 
                        matrix1[i][j] = DataBus[16*(i*4 + j) +: 16];
                
            end

            ALU_Source2: begin
                for (int i = 0; i < 4; i++)
                    for (int j = 0; j < 4; j++)             //load matrices from bus into matrix 2
                        matrix2[i][j] = DataBus[16*(i*4 + j) +: 16];
            end

            AluStatusIn: begin
                opcode = DataBus[7:0];
                // set result to 0 before beginning
                for (int i = 0; i < 4; i++)
                    for (int j = 0; j < 4; j++)
                        result[i][j] = 0;

                case (opcode)
                    MMult1 : begin // multiplication
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                                for (int k = 0; k < 4; k++)
                                result[i][j] += matrix1[i][k] * matrix2[k][j];
                    end
                    MAdd : begin // element wise addition
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                            result[i][j] = matrix1[i][j] + matrix2[i][j];

                    end
                    MSub : begin // element wise subtraction
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                            result[i][j] = matrix1[i][j] - matrix2[i][j];
                    end
                    MTranspose : begin // transposition
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                                result[i][j] = matrix1[j][i];
                    end
                    MScale : begin // scale by row 0 column 0 of matrix2
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                            result[i][j] = matrix1[i][j] * matrix2[0][0];
                    end
                    MScaleImm : begin // scale immediate using 8
                        immediate = 8;
                        for (int i = 0; i < 4; i++)
                            for (int j = 0; j < 4; j++)
                            result[i][j] = matrix1[i][j] * immediate;
                    end
                    
                default: begin      //default output to 0 if opcode isnt recognized
                    DataOut = 256'b0;
                      end
                endcase
            end

            ALU_Result: begin                   //move result into positions of DataOut
                for (int i = 0; i < 4; i++)
                    for (int j = 0; j < 4; j++)
                    DataOut[16*(i*4 + j) +: 16] = result[i][j];
            end

            default: begin
                DataOut = 256'b0;       //default to 0 if unrecognized
            end
        endcase
    end else begin
        ItsMe = 0;
    end
end

assign DataBus = (ItsMe && nRead && nWrite) ? DataOut : 256'bz;

endmodule
