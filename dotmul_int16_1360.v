module dotmul_int16_2720(
    input clk,
    input rst,
    input in_valid,
    input [271:0] in1, // int8 * 34, input 16cycles
    input [271:0] in2, // int8 * 34, input 16cycles
    output reg out_valid,
    output [543:0] out  // int16 *34, output 16cycles
);
// note that this module takes in two int8 inputs and gives an int16 output(used in silu(x1)*x2)
genvar j;
generate
    for (j=0;j<34;j=j+1) begin: gen_dotmul
        mult_gen_2 dot_mul (
        .CLK(clk),  // input wire CLK
        .A(in1[j*8+:8]),      // input wire [7 : 0] A
        .B(in2[j*8+:8]),      // input wire [7 : 0] B
        .P(out[j*16+:16])      // output wire [15 : 0] P
        ); 
    end
endgenerate
always @(posedge clk) begin
    if(rst)begin
        out_valid<=0;
    end
    if(in_valid) begin
        out_valid<=1;
    end else begin
        out_valid<=0;
    end
end
endmodule
