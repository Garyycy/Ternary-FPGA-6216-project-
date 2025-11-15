module TMM_core_test(
    input clk,
    input [3:0] counter,
    input [2047:0] TMM_input, // 256*int8
    input [106559:0] tweight,
    output [2047:0] TMM_output // 256*int8
);
assign TMM_output=TMM_input;

endmodule