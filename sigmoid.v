module sigmoid(
    input clk,
    input in_valid,
    input [2047:0] sig_input, // 256*int8
    output [2047:0] sig_output  // 256*int8
);
genvar i;
generate
for (i=0;i<256;i=i+1)begin: gen_sigmoid_bram
    bram_look_up_int8 bram_look_up_int8_inst (
        .clka(clk),    // input wire clka
        .ena(1),      // input wire ena
        .wea(0),      // input wire [0 : 0] wea
        .addra(sig_input[i*8+:8]),  // input wire [8 : 0] addra
        .dina(0),    // input wire [63 : 0] dina
        .douta(sig_output[i*8+:8])  // output wire [63 : 0] douta
    );
end
endgenerate 
endmodule
