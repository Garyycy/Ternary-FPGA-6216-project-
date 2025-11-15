module Add_Norm(
    input clk,
    input rst,
    input start,
    input [127:0] input_data, // 16*int8*64cycles
    input [127:0] res_act,
    input [127:0] weight_norm, // 16*int8*128cycles
    output [127:0] output_data,
    output reg out_valid
);  
    reg [8:0] counter_RMS;
    reg [8:0] counter_div;
    genvar i1;
    wire [15:0] square_wire [0:15];
    wire [7:0] act_input[0:15];
    wire [7:0] weight_input[0:15];
    reg [17:0] square_part [0:3];
    reg [24:0] square_sum;
    reg [15:0] mean_square;
    wire [15:0] mean_square_wire;
    assign mean_square_wire= mean_square == 0 ? 1 : mean_square;
    wire [15:0] weight_act_wire [0:15];
    reg sqrt_valid;
    wire sqrt_done;
    wire [15:0] rms_wire;
    reg [7:0] rms;
    reg div_start;
    reg Cal_RMS;
    reg div;
    generate
        for(i1=0;i1<16;i1=i1+1) begin : assign_input
            assign act_input[i1]=input_data[i1*8+:8]+res_act[i1*8+:8];
            assign weight_input[i1]=weight_norm[i1*8+:8];
        end
    endgenerate
    generate
        for (i1 = 0; i1 <16; i1 = i1 + 1) begin : gen_sqr
            mult_gen_0 square_inst (
              .CLK(clk),  // input wire CLK
              .A(act_input[i1]),      // input wire [7 : 0] A
              .B(act_input[i1]),      // input wire [7 : 0] B
              .P(square_wire[i1])      // output wire [15 : 0] P
            );
        end
    endgenerate

    generate
        for (i1 = 0; i1 <16; i1 = i1 + 1) begin : gen_mul
            mult_gen_0 mul_inst (
              .CLK(clk),  // input wire CLK
              .A(act_input[i1]),      // input wire [7 : 0] A
              .B(weight_input[i1]),      // input wire [7 : 0] B
              .P(weight_act_wire[i1])      // output wire [15 : 0] P
            );
        end
    endgenerate

    cordic_0 sqrt (
        .aclk(clk),                                        // input wire aclk
        .s_axis_cartesian_tvalid(sqrt_valid),  // input wire s_axis_cartesian_tvalid
        .s_axis_cartesian_tdata(mean_square_wire),    // input wire [15 : 0] s_axis_cartesian_tdata
        .m_axis_dout_tvalid(sqrt_done),            // output wire m_axis_dout_tvalid
        .m_axis_dout_tdata(rms_wire)              // output wire [15 : 0] m_axis_dout_tdata
    );

    genvar j;
    wire [15:0] div_done;
    wire [23:0] whole_out [0:15];
    wire [15:0] dividend [0:15];
    // bram_weightact
    reg [5:0] addr;
    reg wea;
    wire [255:0] din_weightact;
    wire [255:0] dout_weightact;
    bram_weightact_1024 bram_weightact_1024_inst (
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(wea),      // input wire [0 : 0] wea
    .addra(addr),  // input wire [7 : 0] addra
    .dina(din_weightact),    // input wire [255 : 0] dina
    .douta(dout_weightact)  // output wire [255 : 0] douta
    );
    generate
        for(j=0;j<16;j=j+1) begin: assign_weightact
            assign din_weightact[j*16+:16]=weight_act_wire[j];
            assign dividend[j]=dout_weightact[j*16+:16];
        end
    endgenerate
    wire [15:0] ready1;
    wire [15:0] ready2;
    generate
        for (j = 0; j < 16; j = j + 1) begin : gen_div// 64 cycles
            div_gen_1 div_inst ( // 1 cycle
                .aclk(clk),                                      // input wire aclk
                .s_axis_divisor_tvalid(div_start),               // input wire s_axis_divisor_tvalid
                .s_axis_divisor_tready(ready1[j]), 
                .s_axis_divisor_tdata(rms),                      // input wire [7 : 0] s_axis_divisor_tdata
                .s_axis_dividend_tvalid(div_start),              // input wire s_axis_dividend_tvalid
                .s_axis_dividend_tready(ready2[j]),
                .s_axis_dividend_tdata(dividend[j]),             // input wire [15 : 0] s_axis_dividend_tdata
                .m_axis_dout_tvalid(div_done[j]),                  // output wire m_axis_dout_tvalid
                .m_axis_dout_tdata(whole_out[j])                 // output wire [23 : 0] m_axis_dout_tdata
            );
        end
    endgenerate

    generate
        for(j=0;j<16;j=j+1) begin: assign_output
            assign output_data[j*8+:8]=whole_out[j][15:8];
        end
    endgenerate

    integer i;
    always @(posedge clk) begin
        if(rst) begin 
            out_valid<=0;
            square_sum<=0;
            for(i=0;i<4;i=i+1)begin
                square_part[i]<=0;
            end
            counter_RMS<=0;
            counter_div<=0;
            sqrt_valid<=0;
            div_start<=0;
            mean_square<=0;
            rms<=0;
            Cal_RMS<=0;
            div<=0;
            wea<=0;
            addr<=0;
        end 
        if (start) begin
            Cal_RMS<=1;
            sqrt_valid<=0;
            counter_RMS<=0;
            addr<=0;
            wea<=1;
        end
        if(Cal_RMS) begin
            if (sqrt_done) begin
                // get sqrt result
                sqrt_valid<=0;
                counter_div<=0;
                counter_RMS<=0;
                rms<=rms_wire[7:0];
                Cal_RMS<=0;
                div<=1;
                addr<=addr+1;
            end else begin
                counter_RMS<=counter_RMS+1;
                if(counter_RMS==65) begin 
                    // divided by 512
                    mean_square <= square_sum >> 9;
                    square_sum<=0;
                    sqrt_valid<=1;
                end
                // square and accum
                if(counter_RMS<64)begin // counter=0~63
                    for(i=0;i<4;i=i+1)begin
                        square_part[i] <= square_wire[i*4] + square_wire[i*4+1]+ square_wire[i*4+2]+ square_wire[i*4+3];
                    end
                    addr<=addr+1;
                end
                if(counter_RMS==64)begin
                    addr<=0;
                    wea<=0;
                end
                if(counter_RMS>1 && counter_RMS<65) begin // counter=1~64
                    square_sum <= square_sum + square_part[0] + square_part[1]+square_part[2]+square_part[3];
                end
            end
        end
        
        if(div) begin
            counter_div<=counter_div+1;
            div_start<=1;
            if(counter_div<62)begin
                addr<=addr+1;
            end else begin
                addr<=0;
            end
            if(counter_div==1)begin 
                out_valid<=1;
            end else begin
                out_valid<=0;
            end
            if(counter_div==65) begin
                div_start<=0;
                div<=0;
                out_valid<=0;
            end
        end
    end
endmodule