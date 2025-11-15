module RMSNorm_1k(
    input clk,
    input rst,
    input start,
    input [2047:0] input_data, // 256*int8
    input [2047:0] weight_norm, // 256*int8
    output reg [2047:0] output_data, // 256*int8
    output reg out_valid
);  
    
    // 1. square & reduction 
    wire [15:0] square_wire [0:255];
    wire [17:0] square_part_1 [0:63];
    wire [19:0] square_part_2 [0:15];
    wire [21:0] square_part_3 [0:3];
    wire [23:0] square_sum;
    genvar j;
    generate
        for (j = 0; j < 256; j = j + 1) begin : gen_sqr
            mult_gen_0 square_inst (
                .CLK(clk),
                .A(input_data[j*8 +: 8]),
                .B(input_data[j*8 +: 8]),
                .P(square_wire[j])
            );
        end
    endgenerate

    // 改为组合逻辑求和
    genvar i1, i2, i3;
    generate
        for (i1 = 0; i1 < 64; i1 = i1 + 1) begin : gen_part1
            assign square_part_1[i1] =
                square_wire[4*i1] + square_wire[4*i1+1] +
                square_wire[4*i1+2] + square_wire[4*i1+3];
        end
        for (i2 = 0; i2 < 16; i2 = i2 + 1) begin : gen_part2
            assign square_part_2[i2] =
                square_part_1[4*i2] + square_part_1[4*i2+1] +
                square_part_1[4*i2+2] + square_part_1[4*i2+3];
        end
        for (i3 = 0; i3 < 4; i3 = i3 + 1) begin : gen_part3
            assign square_part_3[i3] =
                square_part_2[4*i3] + square_part_2[4*i3+1] +
                square_part_2[4*i3+2] + square_part_2[4*i3+3];
        end
    endgenerate

    assign square_sum =
        square_part_3[0] + square_part_3[1] +
        square_part_3[2] + square_part_3[3];

    // 2. sqrt
    reg sqrt_valid;
    wire sqrt_done;
    reg [15:0] mean_square;
    wire [15:0] mean_square_wire;
    assign mean_square_wire= mean_square == 0 ? 1 : mean_square;
    wire [15:0] rms_wire;
    reg [7:0] rms;

    cordic_0 sqrt (
        .aclk(clk),                                        // input wire aclk
        .s_axis_cartesian_tvalid(sqrt_valid),  // input wire s_axis_cartesian_tvalid
        .s_axis_cartesian_tdata(mean_square_wire),    // input wire [15 : 0] s_axis_cartesian_tdata
        .m_axis_dout_tvalid(sqrt_done),            // output wire m_axis_dout_tvalid
        .m_axis_dout_tdata(rms_wire)              // output wire [15 : 0] m_axis_dout_tdata
    );

    // 3. 1/rms
    wire [15:0] rms_look_up; // div->mul, look-up Table
    (* keep = "true"*) reg [15:0] inv_rms;
    always @(posedge clk) inv_rms <= rms_look_up;
    wire [15:0] div_rms_input [0:255];
    genvar g, k;
    generate
        for (g = 0; g < 16; g = g + 1) begin : g_buf
            (* keep = "true" *) reg [15:0] inv_rms_buf;
            always @(posedge clk) inv_rms_buf <= inv_rms;
            for (k = 0; k < 16; k = k + 1) begin : g_sink
                assign div_rms_input[g*16 + k] = inv_rms_buf;
            end
        end
    endgenerate
    bram_look_up_int8 bram_look_up_int8_inst (
        .clka(clk),    // input wire clka
        .ena(1),      // input wire ena
        .wea(0),      // input wire [0 : 0] wea
        .addra(rms),  // input wire [7 : 0] addra
        .dina(0),    // input wire [15 : 0] dina
        .douta(rms_look_up)  // output wire [15 : 0] douta
    );

    // 4. weight-act mul
    wire [4095:0] weight_act_wire;
    generate
        for (j = 0; j <256; j = j + 1) begin : gen_mul
            mult_gen_0 mul_inst (
              .CLK(clk),  // input wire CLK
              .A(input_data[j*8+:8]),      // input wire [7 : 0] A
              .B(weight_norm[j*8+:8]),      // input wire [7 : 0] B
              .P(weight_act_wire[j*16+:16])      // output wire [15 : 0] P
            );
        end
    endgenerate

    // 5. weight-act bram
    reg [5:0] addr;
    reg wea;
    wire [4095:0] dout_weightact;
    reg [4095:0] dout_weightact_reg;
    bram_width_4096 bram_weightact_inst  (
        .clka(clk),    // input wire clka
        .ena(1),      // input wire ena
        .wea(wea),      // input wire [0 : 0] wea
        .addra(addr),  // input wire [5 : 0] addra
        .dina(weight_act_wire),    // input wire [4095 : 0] dina
        .douta(dout_weightact)  // output wire [4095 : 0] douta
    );

    // 6. div
    wire [31:0] whole_out [0:255]; // 256 * 32bit
    generate
        for (j = 0; j < 256; j = j + 1) begin : gen_rms_div
            div_mul_int8_int16 div_mul_int8_int16_inst (
            .CLK(clk),  // input wire CLK
            .A(dout_weightact_reg[j*16+:16]),      // input wire [15 : 0] A
            .B(div_rms_input[j]),      // input wire [15 : 0] B
            .P(whole_out[j])      // output wire [31 : 0] P
            );
        end
    endgenerate

    // 7. output
    /*
    generate
        for(j=0;j<256;j=j+1) begin: assign_output
            assign output_data[j*8+:8]=whole_out[j][31:24];
        end
    endgenerate
    */
    
    integer i;
    always @(posedge clk) begin
        for(i=0;i<256;i=i+1) begin
            output_data[i*8+:8]<=whole_out[i][31:24];
        end
    end 


    //state logic
    
    reg [8:0] counter_RMS;
    reg [8:0] counter_div;
    reg Cal_RMS;
    reg Div_RMS;
    reg [25:0] sqr_sum_reg;
    reg [2:0] rms_ready;

    always @(posedge clk) begin
        if (rst) begin
            counter_RMS<=0;
            sqr_sum_reg<=0;
            sqrt_valid<=0;
            Cal_RMS<=0;
            wea<=0;
            addr<=0;
            rms_ready<=0;
            out_valid<=0;
        end
        else begin
            if (start) begin 
                Cal_RMS<=1;
                counter_RMS<=1;
                addr<=0;
                wea<=1;
                sqr_sum_reg<=0;
                rms_ready<=0;
            end
            if(Cal_RMS) begin
                counter_RMS<=counter_RMS+1;
                sqr_sum_reg<=sqr_sum_reg+square_sum;
                if(counter_RMS==5) begin
                    mean_square<= sqr_sum_reg >> 10;
                    sqrt_valid<=1;
                    wea<=0;
                end
                else sqrt_valid<=0;

                if (sqrt_done) begin
                    // get sqrt result
                    counter_div<=0;
                    rms<=rms_wire[7:0];
                    rms_ready<=1;
                    addr<=0;
                end
                else addr<=addr+1;
                if(rms_ready!=0) begin
                    rms_ready<=rms_ready+1;
                    if(rms_ready==3) begin
                        Cal_RMS<=0;
                        Div_RMS<=1;
                    end
                end
            end 
            if(Div_RMS) begin
                dout_weightact_reg<=dout_weightact;
                if(counter_div<4) begin
                    addr<=addr+1;
                end
                if(counter_div<8) begin
                    counter_div<=counter_div+1;
                    if(counter_div==3) begin // output begin
                        out_valid<=1;
                    end
                    if(counter_div==7) begin // output end
                        out_valid<=0;
                    end
                end
                else begin
                    counter_div<=0;
                    Div_RMS<=0;
                    addr<=0;
                end
            end
        end
    end
endmodule