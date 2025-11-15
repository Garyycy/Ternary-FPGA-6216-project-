module dotmul_int16(
    input clk,
    input [2047:0] in1, 
    input [2047:0] in2, 
    output [4095:0] out 
);
// note that this module takes in two int8 inputs and gives an int16 output(used in silu(x1)*x2)
genvar j;
generate
    for (j=0;j<256;j=j+1) begin: gen_dotmul
        mult_gen_2 dot_mul (
        .CLK(clk),  // input wire CLK
        .A(in1[j*8+:8]),      // input wire [7 : 0] A
        .B(in2[j*8+:8]),      // input wire [7 : 0] B
        .P(out[j*16+:16])      // output wire [15 : 0] P
        ); 
    end
endgenerate
endmodule
