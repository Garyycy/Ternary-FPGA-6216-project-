module glu(
    input clk,
    input rst,
    input [399:0] glu_in,
    input in_valid,
    output out_valid,
    output [1999:0] glu_out
);

localparam IDLE=0;
localparam WORK=1;
reg start_up;
reg state;
reg [3:0] layer;
wire [11:0] dequant_factor;
wire [5599:0] BitLinear_out1;
wire [5599:0] BitLinear_out2;
wire out_valid_BitLinear1;
wire out_valid_BitLinear2;
wire [559:0] sigmoid_out;
wire [559:0] dotmul_out1;
wire [1119:0] dotmul_out2;
reg [4:0] counter_global;
reg [4:0] counter_ite;
assign dequant_factor=200;

wire [399:0] weight_norm_up_1;
wire [399:0] weight_norm_up_2;
wire [559:0] weight_norm_down;
// BRAM for BitLinear_down, bw=70*int16
reg glu_wea;
reg [5:0] glu_waddr;
reg [5:0] glu_raddr;
wire [1119:0] douta;
(*dont_touch="true"*) bram_in_glu bram_in_glu_inst  ( // BRAM for BitLinear_down input
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(glu_wea),      // out_valid=1, can write
    .addra(glu_waddr),  // input wire [5 : 0] addra
    .dina(dotmul_out1),    // input wire [1119 : 0] dina
    .douta(douta),  // output wire [1119 : 0] douta
    .clkb(clk),    // input wire clkb
    .enb(1),      // input wire enb
    .web(0),      // input wire [0 : 0] web
    .addrb(glu_raddr),  // input wire [5 : 0] addrb
    .dinb(0),    // input wire [1119 : 0] dinb
    .doutb(BitLinear_input_down)  // output wire [1119 : 0] doutb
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
  .dina(0),    // input wire [339 : 0] dina
  .douta(weight_norm_up_1)  // output wire [339 : 0] douta
);
(*dont_touch="true"*) bram_weightnorm_1k bram_weightnorm_1k_inst2 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_123_layer),  // input wire [5 : 0] addra
  .dina(0),    // input wire [339 : 0] dina
  .douta(weight_norm_up_2)  // output wire [339 : 0] douta
);

wire [8:0] addr_normweight_down_layer;
assign addr_normweight_down_layer=64*layer+glu_raddr;
(*dont_touch="true"*) bram_weightnorm_2800 bram_weightnorm_2800_inst (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_normweight_down_layer),  // input wire [5 : 0] addra
  .dina(0),    // input wire [559 : 0] dina
  .douta(weight_norm_4)  // output wire [559 : 0] douta
);
(*dont_touch="true"*) BitLinear_up BitLinear_inst1 (
    .clk(clk),
    .rst(rst),
    .act_in(glu_in),
    .weight_norm(weight_norm_up_1),
    .start(in_valid),
    .out_valid(out_valid_BitLinear1),
    .act_out(BitLinear_out1)
);

(*dont_touch="true"*) BitLinear_up BitLinear_inst2 (
    .clk(clk),
    .rst(rst),
    .act_in(glu_in),
    .weight_norm(weight_norm_up_2),
    .start(in_valid),
    .out_valid(out_valid_BitLinear2),
    .act_out(BitLinear_out2)
);
reg start_down;
(*dont_touch="true"*) BitLinear_down BitLinear_inst_down (
    .clk(clk),
    .rst(rst),
    .act_in(BitLinear_input_down),
    .weight_norm(weight_norm_down),
    .start(start_down),
    .out_valid(out_valid),
    .act_out(glu_out)
);
reg in_valid_sig;
reg [559:0] in_sig;
wire out_valid_sig;
(*dont_touch="true"*) sigmoid_70 sigmoid_inst1 (
    .clk(clk),
    .rst(rst),
    .in_valid(in_valid_sig),
    .in_act(in_sig),
    .dequant_factor(dequant_factor),
    .out_valid(out_valid_sig),
    .out_act(sigmoid_out)
);
reg [559:0] in_dotmul1;
wire out_valid_dotmul1;
(*dont_touch="true"*) dotmul_70 dotmul_inst1 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_sig),
    .in1(sigmoid_out),
    .in2(in_dotmul1),
    .out_valid(out_valid_dotmul1),
    .out(dotmul_out1)
);
reg [559:0] in_dotmul2;
wire out_valid_dotmul2;
(*dont_touch="true"*) dotmul_int16_70 dotmul_inst2 (
    .clk(clk),
    .rst(rst),
    .in_valid(out_valid_dotmul1),
    .in1(dotmul_out1),
    .in2(in_dotmul2),
    .out_valid(out_valid_dotmul2),
    .out(dotmul_out2)
);

always @(posedge clk) begin
    if(rst)begin
        state<=IDLE;
        counter_global<=0;
        in_valid_sig<=0;
        in_sig<=0;
        in_dotmul1<=0;
        counter_ite<=0;
    end

    case(state)
        IDLE: begin
            counter_global<=0;
            if(out_valid_BitLinear1)begin
                state<=WORK;
                counter_ite<=counter_ite+1;
                glu_waddr<=0;
                glu_raddr<=0;
            end else begin
                in_valid_sig<=0;
                in_sig<=0;
                in_dotmul1<=0;
                in_dotmul2<=0;
            end
        end
        WORK: begin
            counter_global<=counter_global+1;
            // sigmoid modules input
            if(counter_global<10)begin // sig input counter=0~9
                in_valid_sig<=1;
                in_sig<=BitLinear_out2[560*counter_global+:560];
            end else begin
                in_valid_sig<=0;
                in_sig<=0;
            end
            if(counter_global>0 && counter_global<11)begin // dotmul1 input,1~10 cycle
                in_dotmul1<=BitLinear_out2[560*(counter_global-1)+:560];
            end else begin
                in_dotmul1<=0;
            end
            if(counter_global>1 && counter_global<12)begin // dotmul2 input,2~11 cycle
                in_dotmul2<=BitLinear_out1[560*(counter_global-2)+:560];
            end else begin
                in_dotmul1<=0;
            end
            // after dotmul2, store the output (1120b*10cycles) to BRAM
            if(counter_global>2 && counter_global<13) begin
                glu_wea<=1;
                glu_waddr<=counter_ite*10+counter_global-2;
            end
            if(counter_global==13)begin
                state<=IDLE;
            end
        end
    endcase
    if(counter_global==13&&counter_ite==0)begin
        glu_raddr<=1;
    end
    if(glu_raddr>0)begin // input 64 cycles
        glu_raddr<=glu_raddr+1;
        if(glu_raddr==1)begin
            start_down<=1;
        end else begin
            start_down<=0;
        end
    end
end
endmodule
