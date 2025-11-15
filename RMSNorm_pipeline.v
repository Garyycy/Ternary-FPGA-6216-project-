module RMSNorm(
    input clk,
    input rst,
    input start,
    input [511:0] input_data,
    input [511:0] weight_norm_in,
    output reg [511:0] output_data,
    output reg out_valid,
    output reg [3:0] counter_output,
    output reg ready
);
    reg [4095:0] act_in;
    reg [4095:0] weight_norm;
    reg [3:0] counter_input;
    reg [7:0] counter_weightact;
    reg [8:0] counter_div;
    genvar i1;
    wire [15:0] square_wire [0:3];
    reg [7:0] act_input[0:3];
    reg [7:0] weight_input[0:3];
    reg [22:0] square_sum[0:3];
    reg [24:0] square_sum_whole;
    reg [15:0] mean_square;
    wire [15:0] weight_act_wire [0:3];
    reg [8191:0] weight_act; // 512*int16
    reg [8191:0] weight_act_reg; // 512*int16
    reg sqrt_valid;
    wire sqrt_done;
    wire [7:0] rms_wire;
    reg [7:0] rms;
    reg div_start;
    reg input_stage;
    reg output_stage;
    generate
        for (i1 = 0; i1 <4; i1 = i1 + 1) begin : gen_sqr
            mult_gen_0 square_inst (
              .CLK(clk),  // input wire CLK
              .A(act_input[i1]),      // input wire [7 : 0] A
              .B(act_input[i1]),      // input wire [7 : 0] B
              .P(square_wire[i1])      // output wire [15 : 0] P
            );
        end
    endgenerate

    generate
        for (i1 = 0; i1 <4; i1 = i1 + 1) begin : gen_mul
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
        .s_axis_cartesian_tdata(mean_square),    // input wire [15 : 0] s_axis_cartesian_tdata
        .m_axis_dout_tvalid(sqrt_done),            // output wire m_axis_dout_tvalid
        .m_axis_dout_tdata(rms_wire)              // output wire [15 : 0] m_axis_dout_tdata
    );

    genvar j;
    wire [3:0] div_done;
    wire [23:0] whole_out [0:3];
    reg [4095:0] act_out;
    reg [15:0] dividend [0:3];
    generate
        for (j = 0; j < 4; j = j + 1) begin : gen_div
            div_gen_1 div_inst ( // 1 cycle
                .aclk(clk),                                      // input wire aclk
                .s_axis_divisor_tvalid(div_start),               // input wire s_axis_divisor_tvalid
                .s_axis_divisor_tdata(rms),                      // input wire [7 : 0] s_axis_divisor_tdata
                .s_axis_dividend_tvalid(div_start),              // input wire s_axis_dividend_tvalid
                .s_axis_dividend_tdata(dividend[j]),             // input wire [15 : 0] s_axis_dividend_tdata
                .m_axis_dout_tvalid(div_done[j]),                  // output wire m_axis_dout_tvalid
                .m_axis_dout_tdata(whole_out[j])                 // output wire [23 : 0] m_axis_dout_tdata
            );
        end
    endgenerate
    integer i;
    always @(posedge clk) begin
        if(rst) begin 
            for(i=0;i<4;i=i+1)begin
                act_input[i]<=0;
                weight_input[i]<=0;
                dividend[i]<=0;
                square_sum[i]<=0;
            end
            for(i=0;i<512;i=i+1)begin
                output_data[i]<=0;
            end
            square_sum_whole<=0;
            weight_act<=0;
            out_valid<=0;
            counter_input<=0;
            counter_div<=0;
            counter_output<=0;
            sqrt_valid<=0;
            div_start<=0;
            act_out<=0;
            act_in<=0;
            weight_norm<=0;
            mean_square<=0;
            rms<=0;
            counter_weightact<=0;
            input_stage<=0;
            output_stage<=0;
            weight_act_reg<=0;
            ready<=0;
        end
        // Stage 1: input & mul
        if(start)begin
            input_stage<=1;
        end
        if(input_stage)begin
            if(counter_input<8) begin
                act_in[counter_input*512 +: 512] <= input_data;
                weight_norm[counter_input*512 +: 512] <= weight_norm_in;
                counter_input<=counter_input+1;
            end else if(counter_input==8)begin 
                counter_input<=counter_input+1;// finish input
                weight_act<=0;
                for(i=0;i<4;i=i+1)begin
                    square_sum[i]<=0;
                    act_input[i]<=act_in[i*8+:8];
                    weight_input[i]<=weight_norm[i*8+:8];
                end
                square_sum_whole<=0;
                counter_weightact<=0;
            end else if(counter_input==9)begin // start caculating
                counter_weightact<=counter_weightact+1;
                // for 128 cycles input
                if(counter_weightact<127) begin
                    for(i=0;i<4;i=i+1)begin
                        act_input[i]<=act_in[(counter_weightact+1)*32+i*8+:8];
                        weight_input[i]<=weight_norm[(counter_weightact+1)*32+i*8+:8];
                    end
                end 
                // output
                if(counter_weightact>0) begin
                    if(counter_weightact<129) begin
                        // collect output
                        for(i=0;i<4;i=i+1)begin
                            square_sum[i] <= square_sum[i] + square_wire[i];
                            weight_act[(4*(counter_weightact-1)+i)*16+:16] <= weight_act_wire[i];
                        end
                    end else if(counter_weightact==129) begin
                        square_sum_whole<=square_sum[0]+square_sum[1]+square_sum[2]+square_sum[3];
                        weight_act_reg<=weight_act;
                    end else if(counter_weightact==130) begin
                        mean_square<=(square_sum_whole>>9==0)?1:square_sum_whole>>9;
                        sqrt_valid<=1;
                    end else if(sqrt_valid) begin
                        sqrt_valid<=0;
                    end else if(sqrt_done) begin
                        counter_input<=0;
                        counter_weightact<=0;
                        input_stage<=0;
                        output_stage<=1;
                        rms<=rms_wire;
                        ready<=1;
                    end                
                end
            end
        end
        // Stage 2: div and output
        if(output_stage) begin
            ready<=0;
            counter_div<=counter_div+1;            
            if(counter_div<128) begin // input:0~127
                div_start<=1;
                for(i=0;i<4;i=i+1)begin
                    dividend[i]<=weight_act[(counter_div*4+i)*16+:16];
                end
            end 
            if(counter_div>1)begin
                if(counter_div<130)begin // output:2~129
                    for(i=0;i<4;i=i+1)begin
                        act_out[(counter_div-2)*32+i*8+:8]<=whole_out[i][15:8];
                    end
                    counter_output<=0;
                end else begin
                    if(counter_output==8)begin
                        counter_div<=0;
                        output_stage<=0;
                        out_valid<=0;
                        output_data<=0;
                        counter_output<=0;
                    end else begin
                        output_data<=act_out[counter_output*512+:512];
                        counter_output<=counter_output+1;
                        out_valid<=1;
                    end
                end
            end
        end
    end
endmodule