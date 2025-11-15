module TerMM_256(
    input clk,
    input accum,
    input [4095:0] input_data,
    input [415:0] ter_weight,
    output [7:0] output_data
);
wire [519:0] decode_weight;
reg signed [17:0] acc_reg;
wire signed [17:0] base;


assign base = accum ?  acc_reg : 18'sd0 ;
assign output_data = (acc_reg > 127)   ? 8'sd127  :
                     (acc_reg < -128) ? -8'sd128 :
                     acc_reg[7:0];
genvar j;
generate
    for (j=0;j<52;j=j+1) begin: gen_decode_weight
         (*keep_hierarchy="true"*) decoder decoder_inst(
            .b(ter_weight[j*8+:8]),
            .t(decode_weight[j*10+:10])
        );
    end
endgenerate

reg signed [8:0]  part_sum_1 [0:127];
reg signed [9:0]  part_sum_2 [0:63];
reg signed [10:0] part_sum_3 [0:31];
reg signed [11:0] part_sum_4 [0:15];
reg signed [12:0] part_sum_5 [0:7];
reg signed [13:0] part_sum_6 [0:3];
reg signed [14:0] part_sum_7 [0:1];
reg signed [15:0] tree_sum16;
wire signed [7:0] adder_input [0:255];




generate
    for (j=0;j<256;j=j+1) begin: adder_input_gen
        assign adder_input[j] = (decode_weight[2*j]==0)     ? 8'sd0 :
                                (decode_weight[2*j+1]==0)   ? input_data[j*16+:8] :
                                                             input_data[j*16+8+:8];
    end
endgenerate

integer i;
always @(posedge clk) begin
    for(i=0;i<128;i=i+1) part_sum_1[i] <= adder_input[2*i] + adder_input[2*i+1];
    for(i=0;i<64;i=i+1)  part_sum_2[i] <= part_sum_1[2*i] + part_sum_1[2*i+1];
    for(i=0;i<32;i=i+1) part_sum_3[i] <= part_sum_2[2*i] + part_sum_2[2*i+1];
    for(i=0;i<16;i=i+1)  part_sum_4[i] <= part_sum_3[2*i] + part_sum_3[2*i+1];
    for(i=0;i<8;i=i+1)  part_sum_5[i] <= part_sum_4[2*i] + part_sum_4[2*i+1];
    for(i=0;i<4;i=i+1)  part_sum_6[i] <= part_sum_5[2*i] + part_sum_5[2*i+1];
    for(i=0;i<2;i=i+1)  part_sum_7[i] <= part_sum_6[2*i] + part_sum_6[2*i+1];
    tree_sum16 <= part_sum_7[0]+part_sum_7[1];
    acc_reg <= base+tree_sum16;
end

endmodule