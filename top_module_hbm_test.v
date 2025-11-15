module top_module_sim(
    input clk_p_0, input clk_n_0,
    input sys_clk_p, input sys_clk_n,
    input [3:0] pci_rxn, input [3:0] pci_rxp,
    output [3:0] pci_txn, output [3:0] pci_txp,
    input rst, input in_valid,
    output reg out_valid
);

integer j;
integer k;
wire clk = clk_p_0;
wire clk_hbm_fifo = clk_p_0;
wire clk_hbm = clk_p_0;
wire sys_clk = sys_clk_p;
wire sys_clk_gt = sys_clk_p;

// -------------------------
// Mock XDMA
// -------------------------
reg [31:0] input_bram_addr;
reg [4095:0] input_activation;

always @(posedge clk) begin
    if (rst) input_bram_addr <= 0;
    else input_bram_addr <= input_bram_addr + 1;
    input_activation <= {256{input_bram_addr[15:0]}}; // 模拟输入数据
end

// -------------------------
// Mock HBM interface
// -------------------------
reg [16:0] hbm_addr;
wire [255:0] hbm_data_0 [0:15];
wire [255:0] hbm_data_1 [0:15];
wire [15:0] hbm_rvalid_0 = 16'hFFFF;
wire [15:0] hbm_rvalid_1 = 16'hFFFF;

genvar i;
generate
    for (i=0;i<16;i=i+1) begin : mock_hbm
        assign hbm_data_0[i] = {256{1'b0}} + hbm_addr + i;
        assign hbm_data_1[i] = {256{1'b1}} + hbm_addr + i;
    end
endgenerate

always @(posedge clk_hbm_fifo) begin
    if (rst) hbm_addr <= 0;
    else hbm_addr <= hbm_addr + 1;
end



// ========================= 改动点 1：去掉 dont_touch 的流水寄存器 + 末端复制 =========================
// 原 3 级流水寄存器：去掉 dont_touch
(* shreg_extract = "no", keep = "true" *)reg [255:0] hbm_data_reg_0_0 [0:15];
(* shreg_extract = "no", keep = "true" *)reg [255:0] hbm_data_reg_0_1 [0:15];
// reg [255:0] hbm_data_reg_0_2 [0:15];
(* shreg_extract = "no", keep = "true" *)reg [255:0] hbm_data_reg_1_0 [0:15]; 
(* shreg_extract = "no", keep = "true" *)reg [255:0] hbm_data_reg_1_1 [0:15];
// reg [255:0] hbm_data_reg_1_2 [0:15];

// 末端复制：每个 lane(256b) 复制给两组 FIFO（2×带宽）
reg [255:0] hbm0_to_f0 [0:15], hbm0_to_f1 [0:15];
reg [255:0] hbm1_to_f2 [0:15], hbm1_to_f3 [0:15];

// ========================= 改动点 2：FIFO 由 6 组降为 4 组（250→125，2×带宽） =========================
wire [26623:0] tweight;         // 保持原宽度与后端取数不变
wire [8191:0]  fifo_douta_0;    // 每半通道 2 组 × 4096b
wire [8191:0]  fifo_douta_1;

reg  [3:0] fifo_wea;
reg  [3:0] fifo_wea_buf;

(*keep="true"*) reg [8:0] fifo_waddr     [0:3];
(*keep="true"*) reg [8:0] fifo_waddr_r   [0:3];
(*keep="true"*) reg [8:0] fifo_waddr_buf [0:3];
reg [8:0] fifo_raddr = 0;

reg phase; // 0/1 相位，用于两组交替写

always @(posedge clk_hbm_fifo) begin // 250MHz（写侧）
    for (j=0; j<4; j=j+1) fifo_waddr_r[j]   <= fifo_waddr[j];
    for (j=0; j<4; j=j+1) fifo_waddr_buf[j] <= fifo_waddr_r[j];
end

generate
    for (i = 0; i < 16; i = i + 1) begin : fifo_gen
        // 组 0（HBM0）
        bram_fifo bram_fifo_0 (
            .clka  (clk_hbm_fifo),
            .ena   (1'b1),
            .wea   (fifo_wea_buf[0]),
            .addra (fifo_waddr_buf[0]),
            .dina  (hbm0_to_f0[i]),
            .douta (fifo_douta_0[(0*4096) + i*256 +: 256]),
            .clkb  (clk),            // 125MHz（读侧）
            .enb   (1'b1),
            .web   (1'b0),
            .addrb (fifo_raddr),
            .dinb  (256'b0),
            .doutb (tweight[(0*4096) + i*256 +: 256])
        );
        // 组 1（HBM0）
        bram_fifo bram_fifo_1 (
            .clka  (clk_hbm_fifo),
            .ena   (1'b1),
            .wea   (fifo_wea_buf[1]),
            .addra (fifo_waddr_buf[1]),
            .dina  (hbm0_to_f1[i]),
            .douta (fifo_douta_0[(1*4096) + i*256 +: 256]),
            .clkb  (clk),
            .enb   (1'b1),
            .web   (1'b0),
            .addrb (fifo_raddr),
            .dinb  (256'b0),
            .doutb (tweight[(1*4096) + i*256 +: 256])
        );
        // 组 2（HBM1）
        bram_fifo bram_fifo_2 (
            .clka  (clk_hbm_fifo),
            .ena   (1'b1),
            .wea   (fifo_wea_buf[2]),
            .addra (fifo_waddr_buf[2]),
            .dina  (hbm1_to_f2[i]),
            .douta (fifo_douta_1[(0*4096) + i*256 +: 256]),
            .clkb  (clk),
            .enb   (1'b1),
            .web   (1'b0),
            .addrb (fifo_raddr),
            .dinb  (256'b0),
            .doutb (tweight[(2*4096) + i*256 +: 256])
        );
        // 组 3（HBM1）
        bram_fifo bram_fifo_3 (
            .clka  (clk_hbm_fifo),
            .ena   (1'b1),
            .wea   (fifo_wea_buf[3]),
            .addra (fifo_waddr_buf[3]),
            .dina  (hbm1_to_f3[i]),
            .douta (fifo_douta_1[(1*4096) + i*256 +: 256]),
            .clkb  (clk),
            .enb   (1'b1),
            .web   (1'b0),
            .addrb (fifo_raddr),
            .dinb  (256'b0),
            .doutb (tweight[(3*4096) + i*256 +: 256])
        );
    end
endgenerate


// Memory for Norm weights
wire [2047:0] weight_norm;
reg [5:0] addr_weight_norm;
bram_width_2048 bram_weightnorm_1k (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(0),      // input wire [0 : 0] wea
  .addra(addr_weight_norm),  // input wire [5 : 0] addra
  .dina(0),    // input wire [2047 : 0] dina
  .douta(weight_norm)  // output wire [2047 : 0] douta
);


// BitLinear
wire [4095:0] norm_input; // width=256*int16, to accomodate int16
wire [2047:0] norm_output;
(*keep="true"*)reg [2047:0] norm_output_reg [0:15];

always @(posedge clk) begin
    for(j=0;j<16;j=j+1)begin
        norm_output_reg[j]<=norm_output;
    end
end

wire norm_out_valid;
reg Norm_start;
wire TMM_out_valid;
wire [2047:0] TMM_output;
reg [3:0] dim_in;
reg [3:0] dim_out;
BitLinear #(
    .NUM_CORES(16),
    .ACT_WORD_BITS(2048),
    .NORM_IN_BITS(4096),
    .NORM_W_BITS(2048),
    .TMM_W_BITS(6656),
    .TMM_OUT_BITS(128),
    .BRAM_ADDR_W(6)
  ) BitLinear_inst (
    .clk(clk),
    .rst(rst),
    .start(Norm_start),
    .dim_in(dim_in),
    .dim_out(dim_out),
    .input_data(norm_input),
    .weight_norm({2048{1'b1}}),
    .tweight_bus({26624{1'b1}}),
    .out_activation(TMM_output),
    .out_valid(TMM_out_valid)
  );

// Norm for Add&Norm
reg [2047:0] add_norm_input;
wire [4095:0] add_norm_input_ext;
generate
    for (i = 0; i < 256; i = i + 1) begin : sign_extend
        assign add_norm_input_ext[i*16 +: 16] = {{8{add_norm_input[i*8 + 7]}}, add_norm_input[i*8 +: 8]};
    end
endgenerate
wire [2047:0] add_norm_out;
wire add_norm_out_valid;
reg add_Norm_start;
reg [2047:0] Add_Norm_act_reg [0:3];
RMSNorm_1k add_norm (
    .clk         (clk),
    .rst         (rst),
    .start       (add_Norm_start),
    .dim_in      (4),
    .input_data  (add_norm_input_ext),
    .weight_norm ({2048{1'b1}}),
    .output_data (add_norm_out),     // 256 * int8
    .out_valid   (add_norm_out_valid)  // asserted for 4 consecutive cycles
);
// BRAM after TMM (BRAM 3)
reg wea_bram3_inst1;
reg [5:0] addr_bram3_inst1;
wire [2047:0] dout_bram3_inst1;

reg wea_bram3_inst2;
reg [5:0] addr_bram3_inst2;
wire [2047:0] dout_bram3_inst2;

reg wea_bram3_inst3;
reg [5:0] addr_bram3_inst3;
wire [2047:0] dout_bram3_inst3;

bram_width_2048 bram3_inst1 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(wea_bram3_inst1),      // input wire [0 : 0] wea
  .addra(addr_bram3_inst1),  // input wire [5 : 0] addra
  .dina(TMM_output_reg),    // input wire [2047 : 0] dina
  .douta(dout_bram3_inst1)  // output wire [2047 : 0] douta
);
bram_width_2048 bram3_inst2 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(wea_bram3_inst2),      // input wire [0 : 0] wea
  .addra(addr_bram3_inst2),  // input wire [5 : 0] addra
  .dina(TMM_output_reg),    // input wire [2047 : 0] dina
  .douta(dout_bram3_inst2)  // output wire [2047 : 0] douta
);
bram_width_2048 bram3_inst3 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(wea_bram3_inst3),      // input wire [0 : 0] wea
  .addra(addr_bram3_inst3),  // input wire [5 : 0] addra
  .dina(TMM_output_reg),    // input wire [2047 : 0] dina
  .douta(dout_bram3_inst3)  // output wire [2047 : 0] douta
);

// sigmoid (implemented by BRAMs)
reg [2047:0] sigmoid_input;
wire [2047:0] sigmoid_output;
generate
    for (i=0;i<256;i=i+1)begin: gen_sigmoid_bram
        bram_sigmoid bram_sigmoid_inst (
            .clka(clk),    // input wire clka
            .ena(1),      // input wire ena
            .wea(0),      // input wire [0 : 0] wea
            .addra(sigmoid_input[i*8+:8]),  // input wire [7 : 0] addra
            .dina(0),    // input wire [7 : 0] dina
            .douta(sigmoid_output[i*8+:8])  // output wire [7 : 0] douta
        );
    end
endgenerate

// the rest of gru
reg [8:0] counter_GRU;
wire [2047:0] BitLinear2_input;
reg [2047:0] BitLinear_out2;
wire gru_out_valid;
reg in_valid_gru;
 gru gru_inst(
    .clk(clk),
    .in_valid(in_valid_gru),
    .sigmoid_output(sigmoid_output),
    .BitLinear_out2(BitLinear_out2),
    .out_valid(gru_out_valid),
    .gru_out(BitLinear2_input)
);



// BRAM before add&Norm (BRAM2)
reg wea_bram2;
reg [5:0] addr_bram2;
wire [2047:0] dout_bram2;

bram_width_2048 bram2 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(wea_bram2),      // input wire [0 : 0] wea
  .addra(addr_bram2),  // input wire [5 : 0] addra
  .dina(TMM_output),    // input wire [2047 : 0] dina
  .douta(dout_bram2)  // output wire [2047 : 0] douta
);

// BRAM after add&Norm (BRAM1)
reg wea_bram1;
reg [5:0] addr_bram1;
wire [2047:0] dout_bram1;

bram_width_2048 bram1 (
  .clka(clk),    // input wire clka
  .ena(1),      // input wire ena
  .wea(wea_bram1),      // input wire [0 : 0] wea
  .addra(addr_bram1),  // input wire [5 : 0] addra
  .dina(norm_output),    // input wire [2047 : 0] dina
  .douta(dout_bram1)  // output wire [2047 : 0] douta
);

// Res Add
wire [2047:0] res_add_act;
generate
    for(i=0;i<256;i=i+1)begin: Res_Add_inst
        assign res_add_act[i*8+:8]=dout_bram1[i*8+:8]+dout_bram2[i*8+:8];
    end
endgenerate

// the rest of GLU
wire [4095:0] BitLinear_down_input; // 256*int16
reg [4:0] BitLinear_out1_index;
reg [4:0] BitLinear_out2_index;
reg BitLinear_down_start;
 glu glu_inst(
    .clk(clk),
    .sigmoid_output(sigmoid_output),
    .BitLinear_out1(BitLinear_out_reg[BitLinear_out1_index]),
    .BitLinear_out2(BitLinear_out_reg[BitLinear_out2_index]),
    .glu_out(BitLinear_down_input)
);

// overall logic
reg [3:0] state=3'b0;
localparam IDLE=0;

localparam BitLinear_GRU=1;
reg [8:0] counter_GRUNorm_1_in; // input 4*3=12 cycles
reg [8:0] counter_GRUNorm_1_out; // output 4*3=12 cycles

localparam GRUTMM_1=2;
reg [8:0] counter_GRUTMM_1; // input 4*4*3=48 cycles

localparam GRU_rest=3;


localparam GRUNorm_2=4;
reg [8:0] counter_GRUNorm_2_out; // output 4 cycles

localparam GRUTMM_2=5;
reg [8:0] counter_GRUTMM_2; // input 4*4=16 cycles

localparam AddNorm_1=6;
reg [8:0] counter_AddNorm_1_in; // input 4 cycles
reg [8:0] counter_AddNorm_1_out; // output 4 cycles

localparam BitLinear_GLU=7;
reg [8:0] counter_GLUNorm_1_in; // input 4*2=8 cycles
reg [8:0] counter_GLUNorm_1_out; // output 4*2=8 cycles
wire [4095:0]  GLU_BitLinear_in;
generate
    for (i = 0; i < 256; i = i + 1) begin : sign_extend_glu_in
        assign GLU_BitLinear_in[i*16 +: 16] = {{8{Add_Norm_act_reg[counter_GLUNorm_1_in][i*8 + 7]}}, Add_Norm_act_reg[counter_GLUNorm_1_in][i*8 +: 8]};
    end
endgenerate


localparam GLUTMM_1=8;
reg [8:0] counter_GLUTMM_1; // input 4*11*2=88 cycles

localparam GLU_rest=9;
reg [8:0] counter_GLU;

localparam GLUNorm_2=10;
reg [8:0] counter_GLUNorm_2_in; // input 11 cycles
reg [8:0] counter_GLUNorm_2_out; // output 4 cycles

localparam GLUTMM_2=11;
reg [8:0] counter_GLUTMM_2; // input 11*4=44 cycles

localparam AddNorm_2=12;
reg [8:0] counter_AddNorm_2_in; // input 4 cycles
reg [8:0] counter_AddNorm_2_out; // output 4 cycles


// assign Norm_unit input
generate
    assign norm_input=(state==BitLinear_GRU)? input_activation :
                      (state==GRU_rest)? BitLinear2_input:
                      (state==BitLinear_GLU)? GLU_BitLinear_in:
                      (state==GLU_rest)? BitLinear_down_input:
                      4095'b0;
endgenerate


// ===== 写侧 250MHz：HBM 仅一级流水 + 两组交替写；读侧 125MHz 保持 =====
always @(posedge clk_hbm_fifo) begin // 250MHz
    if(rst) begin
        hbm_addr<=0;
        for(j=0;j<4;j=j+1) fifo_waddr[j]<=0;
        phase <= 1'b0;
    end else begin
        hbm_addr<=hbm_addr+1;
        for(j=0;j<4;j=j+1) fifo_waddr[j]<=fifo_waddr[j]+1;
        phase <= ~phase;
    end

    // 一级流水（HBM→寄存器）
    for(j=0;j<16;j=j+1)begin
        hbm_data_reg_0_0[j] <= hbm_data_0[j];
        hbm_data_reg_1_0[j] <= hbm_data_1[j];
        hbm_data_reg_0_1[j] <= hbm_data_reg_0_0[j];
        hbm_data_reg_1_1[j] <= hbm_data_reg_1_0[j];
        // 末端复制：每半通道两份
        hbm0_to_f0[j] <= hbm_data_reg_0_1[j];
        hbm0_to_f1[j] <= hbm_data_reg_0_1[j];

        hbm1_to_f2[j] <= hbm_data_reg_1_1[j];
        hbm1_to_f3[j] <= hbm_data_reg_1_1[j];
    end

    // 两相交替写两组 FIFO（每半通道 2 组）
    fifo_wea      <= (phase) ? 4'b1010 : 4'b0101; // {组3,组2,组1,组0}
    fifo_wea_buf  <= fifo_wea;                    // 与地址对齐用
end

reg [3:0] TMM_out_cnt;
reg [1:0] BitLinear_cnt;
reg [2047:0] BitLinear_out_reg [0:21]; 

always @(posedge clk) begin
    if(state==IDLE) begin
        out_valid<=0;
        wea_bram3_inst1<=0;
        addr_bram3_inst1<=0;
        wea_bram3_inst2<=0;
        addr_bram3_inst2<=0;
        wea_bram3_inst3<=0;
        addr_bram3_inst3<=0;
        in_valid_gru<=0;
        wea_bram2<=0;
        addr_bram2<=0;
        counter_GRUNorm_1_in<=0;
        counter_GRUNorm_1_out<=0;
        counter_GRUTMM_1<=0;
        counter_GRU<=0;
        counter_GRUNorm_2_out<=0;
        counter_GRUTMM_2<=0;
        counter_AddNorm_1_in<=0;
        counter_AddNorm_1_out<=0;
        counter_GLUNorm_1_in<=0;
        counter_GLUNorm_1_out<=0;
        counter_GLUTMM_1<=0;
        counter_GLUNorm_2_in<=0;
        counter_GLUNorm_2_out<=0;
        counter_GLUTMM_2<=0;
        counter_GLU<=0;
        counter_AddNorm_2_in<=0;
        counter_AddNorm_2_out<=0;
        fifo_raddr<=0;
        input_bram_addr<=0;
        TMM_out_cnt<=0;
        BitLinear_cnt<=0;
        dim_in<=0;
        dim_out<=0;
        for(j=0;j<4;j=j+1) Add_Norm_act_reg[j]<=0;
        if(in_valid) state<=BitLinear_GRU;
    end else begin
        if(state==BitLinear_GRU) begin
            // input from external xdma
            // get data from BRAM1 and BRAM_weight_norm
            if(counter_GRUNorm_1_in<4) begin
                counter_GRUNorm_1_in<=counter_GRUNorm_1_in+1;
                addr_weight_norm<=addr_weight_norm+1;
                if(counter_GRUNorm_1_in==0) begin
                    Norm_start<=1;
                    dim_in<=4;
                    dim_out<=4;
                    input_bram_addr<=1;
                end else begin
                    Norm_start<=0;
                    input_bram_addr<=input_bram_addr+1;
                end
            end else begin
                Norm_start<=0;
                input_bram_addr<=0;
            end
            if(TMM_out_valid) begin
                if(TMM_out_cnt!=3) begin
                    TMM_out_cnt<=TMM_out_cnt+1;
                end else begin
                    TMM_out_cnt<=0;
                    if(BitLinear_cnt!=2) begin
                        BitLinear_cnt<=BitLinear_cnt+1;
                    end else begin
                        BitLinear_cnt<=0;
                        state<=GRU_rest;
                    end
                    counter_GRUNorm_1_in<=0;
                end
                if(BitLinear_cnt==0)begin
                    BitLinear_out_reg[TMM_out_cnt]<=TMM_output;
                end else if (BitLinear_cnt==1) begin
                    BitLinear_out_reg[4+TMM_out_cnt]<=TMM_output;
                end else if (BitLinear_cnt==2) begin
                    BitLinear_out_reg[8+TMM_out_cnt]<=TMM_output;
                end
            end
        end else if(state==GRU_rest) begin
            counter_GRU<=counter_GRU+1;
            if(counter_GRU<4)begin // sig2
                sigmoid_input<=BitLinear_out_reg[counter_GRU+4];
            end else if(counter_GRU>4 && counter_GRU<9) begin // sig1
                in_valid_gru<=0;
                sigmoid_input<=BitLinear_out_reg[counter_GRU-5];
            end else if(counter_GRU>10 && counter_GRU<15) begin // sig3
                sigmoid_input<=BitLinear_out_reg[counter_GRU-3];
            end 
            if(counter_GRU>2 && counter_GRU<7) begin // 4-7
                BitLinear_out2 <= BitLinear_out_reg[counter_GRU+4];
            end
            if(counter_GRU==2) in_valid_gru<=1;
            else in_valid_gru<=0;

            if(gru_out_valid) begin
                Norm_start<=1;
                dim_in<=4;
                dim_out<=4;
            end else begin
                Norm_start<=0;
            end
            if(counter_GRU>12 && counter_GRU<17) begin
                addr_weight_norm<=addr_weight_norm+1;
            end
            if(TMM_out_valid) begin
                BitLinear_out_reg[TMM_out_cnt]<=TMM_output;
                if(TMM_out_cnt!=3) begin
                    TMM_out_cnt<=TMM_out_cnt+1;
                end else begin
                    TMM_out_cnt<=0;
                    state<=AddNorm_1;
                    for(j=0;j<4;j=j+1)begin
                        for(k=0;k<256;k=k+1)begin
                            Add_Norm_act_reg[j][k*8+:8]<=Add_Norm_act_reg[j][k*8+:8]+BitLinear_out_reg[j][k*8+:8];
                        end
                    end
                    counter_AddNorm_1_in<=0;
                    add_Norm_start<=1;
                end
            end
        end else if(state==AddNorm_1) begin
            if(counter_AddNorm_1_in<4) begin
                counter_AddNorm_1_in<=counter_AddNorm_1_in+1;
                add_norm_input<=Add_Norm_act_reg[counter_AddNorm_1_in];
                add_Norm_start<=0;
                counter_AddNorm_1_out<=0;
            end
            if(add_norm_out_valid)begin
                if(counter_AddNorm_1_out<4) begin
                    counter_AddNorm_1_out<=counter_AddNorm_1_out+1;
                    Add_Norm_act_reg[counter_AddNorm_1_out]<=add_norm_out;
                end
            end
            if(counter_AddNorm_1_out==3) begin
                Norm_start<=1;
                dim_in<=4;
                dim_out<=11;
            end else begin
                Norm_start<=0;
            end
            if(counter_AddNorm_1_out==4) begin
                counter_AddNorm_1_in<=0;
                counter_AddNorm_1_out<=0;
                state<= BitLinear_GLU;
            end
        end else if(state==BitLinear_GLU) begin
            // note: act will repeat 2 times for 2 BitLinears
            if(counter_GLUNorm_1_in<4) begin
                counter_GLUNorm_1_in<=counter_GLUNorm_1_in+1;
                addr_weight_norm<=addr_weight_norm+1;
            end else if (Norm_start) begin
                Norm_start<=0;
                counter_GLUNorm_1_in<=0;
            end
            if(TMM_out_valid) begin
                if(TMM_out_cnt!=dim_out-1)begin
                    TMM_out_cnt<=TMM_out_cnt+1;
                end else begin
                    TMM_out_cnt<=0;
                    if(BitLinear_cnt!=1) begin
                        BitLinear_cnt<=BitLinear_cnt+1;
                        Norm_start<=1;
                    end else begin
                        BitLinear_cnt<=0;
                        state<=GLU_rest;
                    end
                end
                if(BitLinear_cnt==0)begin
                    BitLinear_out_reg[TMM_out_cnt]<=TMM_output;
                end else if (BitLinear_cnt==1) begin
                    BitLinear_out_reg[11+TMM_out_cnt]<=TMM_output;
                end
            end 
        end else if(state==GLU_rest) begin
            counter_GLU<=counter_GLU+1;
            if(counter_GLU==15) begin
                Norm_start<=1;
                dim_in<=11;
                dim_out<=4;
            end else begin
                Norm_start<=0;
            end
            if(counter_GLU<11)begin // sig 0-10
                sigmoid_input<=BitLinear_out_reg[counter_GLU+11];
            end
            if(counter_GLU>1 && counter_GLU<13) begin // 3-13
                BitLinear_out1_index<=counter_GLU-2;
                BitLinear_out2_index<=counter_GLU+9;
            end
            
            if(TMM_out_valid) begin
                BitLinear_out_reg[TMM_out_cnt]<=TMM_output;
                if(TMM_out_cnt!=dim_out-1)begin
                    TMM_out_cnt<=TMM_out_cnt+1;
                end else begin
                    TMM_out_cnt<=0;
                    state<=AddNorm_2;
                    for(j=0;j<4;j=j+1)begin
                        for(k=0;k<256;k=k+1)begin
                            Add_Norm_act_reg[j][k*8+:8]<=Add_Norm_act_reg[j][k*8+:8]+BitLinear_out_reg[j][k*8+:8];
                        end
                    end
                    counter_AddNorm_2_in<=0;
                    add_Norm_start<=1;
                end
            end
        end else if(state==AddNorm_2) begin
            if(counter_AddNorm_2_in<4) begin
                counter_AddNorm_2_in<=counter_AddNorm_2_in+1;
                add_norm_input<=Add_Norm_act_reg[counter_AddNorm_2_in];
                add_Norm_start<=0;
                counter_AddNorm_2_out<=0;
            end
            if(add_norm_out_valid)begin
                if(counter_AddNorm_2_out<4) begin
                    counter_AddNorm_2_out<=counter_AddNorm_2_out+1;
                    Add_Norm_act_reg[counter_AddNorm_2_out]<=add_norm_out;
                end
            end

            if(counter_AddNorm_2_out==4) begin
                counter_AddNorm_2_in<=0;
                counter_AddNorm_2_out<=0;
                state<= IDLE;
                out_valid<=1;
            end
        end
    end
end

endmodule