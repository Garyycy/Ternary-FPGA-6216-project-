module glu(
    input clk,
    input [2047:0] sigmoid_output,
    input [2047:0] BitLinear_out1,
    input [2047:0] BitLinear_out2,
    output [4095:0] glu_out
);

reg [2047:0] BitLinear_out1_reg;
wire [2047:0] dotmul_out1;


(*dont_touch="true"*) dotmul dotmul_inst1 (
    .clk(clk),
    .in1(sigmoid_output),
    .in2(BitLinear_out2),
    .out(dotmul_out1)
);

(*dont_touch="true"*) dotmul_int16 dotmul_inst2 (
    .clk(clk),
    .in1(BitLinear_out1_reg),
    .in2(dotmul_out1),
    .out(glu_out)
);

always @(posedge clk) begin
    BitLinear_out1_reg<=BitLinear_out1;
end
endmodule
