module dotmul(
    input clk,
    input [2047:0] in1, // 256*int8
    input [2047:0] in2, 
    output [2047:0] out  
);
wire [4095:0] out_temp;
genvar j;
generate
    for (j=0;j<256;j=j+1) begin: gen_dotmul
        mult_gen_0 dot_mul (
        .CLK(clk),  // input wire CLK
        .A(in1[j*8+:8]),      // input wire [7 : 0] A
        .B(in2[j*8+:8]),      // input wire [7 : 0] B
        .P(out_temp[j*16+:16])      // output wire [15 : 0] P
        );
        assign out[j*8+:8]=out_temp[j*16+7+:8]; // right shift 7 bit to int8
    end
endgenerate

endmodule
