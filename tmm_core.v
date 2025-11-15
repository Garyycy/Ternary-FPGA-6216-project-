module TMM_core(
    input clk,
    input accum,
    input [2047:0] TMM_input, // 256*int8
    input [6655:0] tweight, // 416*16
    output [127:0] TMM_output // 16*int8
);
wire [4095:0] TMM_double_input;

// pre-cal the negative input
genvar i; 
generate
    for(i=0;i<256;i=i+1)begin: cal_neg
        assign TMM_double_input[i*16+:8]=TMM_input[i*8+:8];
        assign TMM_double_input[i*16+8+:8]=~TMM_input[i*8+:8]+1;
    end
endgenerate

// 16 * TMM_256
generate
    for (i = 0; i < 16; i = i + 1) begin : gen_TerMM
        TerMM_256 TerMM_inst (
            .clk(clk),
            .accum(accum),
            .input_data(TMM_double_input),
            .ter_weight(tweight[i*416+:416]),
            .output_data(TMM_output[i*8+:8])
        );
    end
endgenerate

endmodule