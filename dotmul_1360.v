module dotmul_2720(
    input clk,
    input rst,
    input in_valid,
    input [271:0] in1, // int8 * 34, input 16cycles
    input [271:0] in2, // int8 * 34, input 16cycles
    output reg out_valid,
    output [271:0] out  // int8 *34, output 16cycles
);
wire [543:0] out_temp;
genvar j;
generate
    for (j=0;j<34;j=j+1) begin: gen_dotmul
        mult_gen_2 dot_mul (
        .CLK(clk),  // input wire CLK
        .A(in1[j*8+:8]),      // input wire [7 : 0] A
        .B(in2[j*8+:8]),      // input wire [7 : 0] B
        .P(out_temp[j*16+:16])      // output wire [15 : 0] P
        );
        assign out[j*8+:8]=out_temp[j*16+7+:8]; // right shift 7 bit to int8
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
