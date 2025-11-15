module Dequant(
    input clk,
    input rst,
    input in_valid,
    input [4095:0] in_act,
    input [11:0] dequant_factor,
    output reg out_valid,
    output [6143:0] out_act  // 4:8 fix point
);
wire [19:0] dequant_result[0:511];
genvar i;
generate
    for (i=0;i<512;i=i+1) begin: gen_dequant_mul
        mult_gen_1 dequant_mul (
        .CLK(clk),  // input wire CLK
        .A(in_act[i*8+:8]),      // input wire [7 : 0] A
        .B(dequant_factor),      // input wire [11 : 0] B
        .CE(in_valid),    // input wire CE
        .P(dequant_result[i])      // output wire [19 : 0] P
        );
        assign out_act[i*12+:12]=($signed(dequant_result[i])>2047)? 2047:
                                 ($signed(dequant_result[i])<-2048)? -2048:
                                 dequant_result[i][11:0];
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

