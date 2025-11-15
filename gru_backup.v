module gru(
    input clk,
    input rst,
    input in_valid,
    input [399:0] gru_in,
    output out_valid,
    output [999:0] gru_out
);
localparam IDLE=0;
localparam WORK=1;
reg state;
reg [3:0] counter_ite;
wire [11:0] dequant_factor;
reg start_123;
reg start_4;
wire [1999:0] BitLinear_out1;
wire [1999:0] BitLinear_out2;
wire [1999:0] BitLinear_out3;

wire [399:0] sigmoid_out1;
wire [399:0] sigmoid_out2;
wire [399:0] sigmoid_out3;
wire [399:0] dotmul_out1;
wire [399:0] dotmul_out2;
wire [399:0] dotmul_out3;
wire [399:0] dotmul_out4;
assign dequant_factor=200;
wire out_valid_sig1;
wire out_valid_sig2;
wire out_valid_sig3;
wire out_valid_BitLinear1;
wire out_valid_BitLinear2;
wire out_valid_BitLinear3;
wire out_valid_dotmul1;
wire out_valid_dotmul2;
wire out_valid_dotmul3;
wire out_valid_dotmul4;
wire [399:0] ht_input;
wire [399:0] ht_output;
reg [4:0] counter_global;
reg in_valid_sig1;
reg in_valid_sig2;
reg in_valid_sig3;
reg [399:0] in_sig1; // 50*int8
reg [399:0] in_sig2;
reg [399:0] in_sig3;
reg [399:0] dotmul2_input2;
wire [399:0] dotmul3_input1;
reg BitLinear4_input_state;
wire [399:0] weight_norm_1;
wire [399:0] weight_norm_2;
wire [399:0] weight_norm_3;
wire [399:0] weight_norm_4;
// BRAM for BitLinear4
reg gru_wea;
wire [399:0] doutb_2;
reg [5:0] gru_waddr;
reg [5:0] gru_raddr;
(*dont_touch="true"*) bram_in_gru bram_in_gru_inst  ( // BRAM for BitLinear4 input
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(gru_wea),      // out_valid=1, can write
    .addra(gru_waddr),  // input wire [5 : 0] addra
    .dina(dotmul_out4),    // input wire [399 : 0] dina
    .douta(doutb_2),  // output wire [399 : 0] douta
    .clkb(clk),    // input wire clkb
    .enb(1),      // input wire enb
    .web(0),      // input wire [0 : 0] web
    .addrb(gru_raddr),  // input wire [5 : 0] addrb
    .dinb(0),    // input wire [399 : 0] dinb
    .doutb(BitLinear_input4)  // output wire [399 : 0] doutb
);
// weight_norm brams
reg [5:0] addr_normweight_123;
wire [8:0] addr_normweight_123_layer;
assign addr_normweight_123_layer=64*layer+addr_normweight_123;
(*dont_touch="true"*) bram_weightnorm_1k bram_weightnorm_1k_inst1 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_123_layer),  // input wire [8 : 0] addra
  .dina(0),    // input wire [399 : 0] dina
  .douta(weight_norm_1)  // output wire [399 : 0] douta
);
(*dont_touch="true"*) bram_weightnorm_1k bram_weightnorm_1k_inst2 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_123_layer),  // input wire [5 : 0] addra
  .dina(0),    // input wire [399 : 0] dina
  .douta(weight_norm_2)  // output wire [399 : 0] douta
);
(*dont_touch="true"*) bram_weightnorm_1k bram_weightnorm_1k_inst3 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_123_layer),  // input wire [5 : 0] addra
  .dina(0),    // input wire [399 : 0] dina
  .douta(weight_norm_3)  // output wire [399 : 0] douta
);
wire [8:0] addr_normweight_4_layer;
assign addr_normweight_4_layer=64*layer+gru_raddr;
(*dont_touch="true"*) bram_weightnorm_1k bram_weightnorm_1k_inst4 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_4_layer),  // input wire [5 : 0] addra
  .dina(0),    // input wire [399 : 0] dina
  .douta(weight_norm_4)  // output wire [399 : 0] douta
);
(*dont_touch="true"*) BitLinear_gru BitLinear_inst1 (
    .clk(clk),
    .rst(rst),
    .act_in(gru_in),
    .weight_norm(weight_norm_1),
    .start(start_123),
    .out_valid(out_valid_BitLinear1),
    .act_out(BitLinear_out1)
);

(*dont_touch="true"*) BitLinear_gru BitLinear_inst2 (
    .clk(clk),
    .rst(rst),
    .act_in(gru_in),
    .weight_norm(weight_norm_2),
    .start(start_123),
    .out_valid(out_valid_BitLinear2),
    .act_out(BitLinear_out2)
);

(*dont_touch="true"*) BitLinear_gru BitLinear_inst3 (
    .clk(clk),
    .rst(rst),
    .act_in(gru_in),
    .weight_norm(weight_norm_3),
    .start(start_123),
    .out_valid(out_valid_BitLinear3),
    .act_out(BitLinear_out3)
);

(*dont_touch="true"*) BitLinear_gru BitLinear_inst4 (
    .clk(clk),
    .rst(rst),
    .act_in(BitLinear_input4),
    .weight_norm(weight_norm_4),
    .start(start_4),
    .out_valid(out_valid_BitLinear4),
    .act_out(gru_out)
);

(*dont_touch="true"*) sigmoid sigmoid_inst1 (
    .clk(clk),
    .rst(rst),
    .in_valid(in_valid_sig1),
    .in_act(in_sig1),
    .dequant_factor(dequant_factor),
    .out_valid(out_valid_sig1),
    .out_act(sigmoid_out1)
);

(*dont_touch="true"*) sigmoid sigmoid_inst2 (
    .clk(clk),
    .rst(rst),
    .in_valid(in_valid_sig2),
    .in_act(in_sig2),
    .dequant_factor(dequant_factor),
    .out_valid(out_valid_sig2),
    .out_act(sigmoid_out2)
);

(*dont_touch="true"*) sigmoid sigmoid_inst3 (
    .clk(clk),
    .rst(rst),
    .in_valid(in_valid_sig3),
    .in_act(in_sig3),
    .dequant_factor(dequant_factor),
    .out_valid(out_valid_sig3),
    .out_act(sigmoid_out3)
);

(*dont_touch="true"*) dotmul dotmul_inst1 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_sig1),
    .in1(sigmoid_out1),
    .in2(ht_input),
    .out_valid(out_valid_dotmul1),
    .out(dotmul_out1)
);

(*dont_touch="true"*) dotmul dotmul_inst2 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_sig2),
    .in1(sigmoid_out2),
    .in2(dotmul2_input2),
    .out_valid(out_valid_dotmul2),
    .out(dotmul_out2)
);
// BRAM for ht
reg ht_wea;
reg [5:0] ht_waddr;
reg [5:0] ht_raddr;
wire [399:0] doutb_1;
(*dont_touch="true"*) bram_ht bram_ht_inst  (
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(ht_wea),      // out_valid=1, can write
    .addra(ht_waddr),  // input wire [5 : 0] addra
    .dina(0),    // input wire [399 : 0] dina
    .douta(ht_output),  // output wire [399 : 0] douta
    .clkb(clk),    // input wire clkb
    .enb(1),      // input wire enb
    .web(0),      // input wire [0 : 0] web
    .addrb(ht_raddr),  // input wire [5 : 0] addrb
    .dinb(ht_input),    // input wire [399 : 0] dinb
    .doutb(doutb_1)  // output wire [399 : 0] doutb
);

// assign dotmul3_input1=1-ft, every digit is ~; also gen ht add
genvar i1;
generate
    for (i1=0;i1<16;i1=i1+1) begin: gen_reverse_and_add
        assign dotmul3_input1[i1*8+:8]=8'b01111111-sigmoid_out1[i1*8+:8];
    end
    assign ht_output=dotmul_out1+dotmul_out3;
endgenerate

(*dont_touch="true"*) dotmul dotmul_inst3 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_dotmul2),
    .in1(dotmul3_input1),
    .in2(dotmul_out2),
    .out_valid(out_valid_dotmul3),
    .out(dotmul_out3)
);

(*dont_touch="true"*) dotmul dotmul_inst4 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_sig3),
    .in1(ht_output),
    .in2(sigmoid_out3),
    .out_valid(out_valid_dotmul4),
    .out(dotmul_out4)
);

always @(posedge clk) begin
    if(rst)begin
        state<=IDLE;
        counter_global<=0;
        in_valid_sig1<=0;
        in_valid_sig2<=0;
        in_valid_sig3<=0;
        in_sig1<=0;
        in_sig2<=0;
        in_sig3<=0;
        dotmul2_input2<=0;
        counter_ite<=0;
        addr_normweight_123<=0;
        start_123<=0;
        start_4<=0;
    end
    if(in_valid||addr_normweight_123>0)begin// wait for 2 cycles to read norm_weight
        addr_normweight_123<=addr_normweight_123+1;
        if(addr_normweight_123==1)begin
            start_123<=1;
        end else begin
            start_123<=0;
        end
        // when addr=63,next=0
    end

    case(state)
        IDLE: begin
            counter_global<=0;
            if(out_valid_BitLinear2)begin
                state<=WORK;
                counter_ite<=counter_ite+1;
                gru_waddr<=0;
                gru_raddr<=0;
            end else begin
                in_valid_sig1<=0;
                in_valid_sig2<=0;
                in_valid_sig3<=0;
                in_sig1<=0;
                in_sig2<=0;
                in_sig3<=0;
                dotmul2_input2<=0;
            end
        end
        WORK: begin
            counter_global<=counter_global+1;
            // sigmoid modules input
            if(counter_global<5)begin // sig2 input counter=0~4
                in_valid_sig2<=1;
                in_sig2<=BitLinear_out2[399*counter_global+:399];
            end else begin
                in_valid_sig2<=0;
                in_sig2<=0;
            end
            if(counter_global>0 && counter_global<6)begin // sigmoid 1 input,1~5 cycle
                in_valid_sig1<=1;
                in_sig1<=BitLinear_out1[399*(counter_global-1)+:399];
            end else begin
                in_valid_sig1<=0;
                in_sig1<=0;
            end
            if(counter_global>1 && counter_global<7)begin // sigmoid 3 input,2~6 cycle
                in_valid_sig3<=1;
                in_sig3<=BitLinear_out3[399*(counter_global-2)+:399];
            end else begin
                in_valid_sig3<=0;
                in_sig3<=0;
            end
            if(counter_global>3 && counter_global<9)begin // dotmul2_input2 4~8 cycle
                dotmul2_input2<=BitLinear_out2[399*(counter_global-4)+:399];
            end else begin
                dotmul2_input2<=0;
            end
            // ht input 5~8->read 3~7
            if(counter_global>2 && counter_global<8)begin
                ht_raddr<=counter_ite*4+counter_global-3;
            end
            // ht update,7~11
            if(counter_global>6 && counter_global<12)begin
                ht_wea<=1;
                ht_waddr<=counter_ite*4+counter_global-7;
            end else begin
                ht_wea<=0;
            end
            // after dotmul4(8~12), store the output (399b*5cycles) to BRAM
            if(counter_global>7 && counter_global<13) begin
                gru_wea<=1;
                gru_waddr<=counter_ite*5+counter_global-8;
            end
            if(counter_global==12)begin
                state<=IDLE;
            end
        end
    endcase
    if(counter_global==12&&counter_ite==0)begin
        gru_raddr<=1;
    end
    if(gru_raddr>0)begin // input 64 cycles
        gru_raddr<=gru_raddr+1;
        if(gru_raddr==1)begin
            start_4<=1;
        end else begin
            start_4<=0;
        end
    end
end
endmodule
