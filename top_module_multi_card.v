module top_module(
    input clk_p_0, // sysclk0
    input clk_n_0,
    input sys_clk_p, // pcierefclk
    input sys_clk_n,
    input [3:0] pci_rxn,
    input [3:0] pci_rxp,
    output [3:0] pci_txn,
    output [3:0] pci_txp,
    input rst,
    input in_valid,
    output reg out_valid
);
// clk tree
genvar i;
integer j;
integer k;
wire locked_1;
wire locked_2;
wire clk;
wire clk_100;
wire clk_hbm_fifo;
IBUFDS u_hbm_refclk_ibuf (
    .I (clk_p_0),
    .IB(clk_n_0),
    .O (clk_100)
  );
clk_wiz_sys clk_wiz_sys_inst
   (
    // Clock out ports
    .clk_out1(clk),     // output clk_out1, 120Mhz
    .clk_out2(clk_hbm_fifo),         // output clk_out2, 240Mhz
    .clk_in1(clk_100)    // input clk_in1_p
);

// input xdma
reg [31:0] input_bram_addr;
wire [255:0] input_activation;
wire sys_clk;
wire sys_clk_gt;
IBUFDS_GTE4 # (.REFCLK_HROW_CK_SEL(2'b00)) refclk_ibuf (.O(sys_clk_gt), .ODIV2(sys_clk), .I(sys_clk_p), .CEB(1'b0), .IB(sys_clk_n));
reg [255:0] output_activation;
reg [31:0] xdma_we;
xdma_bram u_xdma_bram (
    .BRAM_PORTB_0_addr (input_bram_addr),    
    .BRAM_PORTB_0_clk  (clk),     
    .BRAM_PORTB_0_din  (output_activation),      
    .BRAM_PORTB_0_dout (input_activation),            
    .BRAM_PORTB_0_en   (1'b1),        
    .BRAM_PORTB_0_rst  (rst),  
    .BRAM_PORTB_0_we   (xdma_we),       
    .m_axi_aclk_0 (clk), //150MHz
    .m_axi_aresetn_0 (rst),
    .pci_express_x4_rxn(pci_rxn),     
    .pci_express_x4_rxp(pci_rxp),
    .pci_express_x4_txn(pci_txn),
    .pci_express_x4_txp(pci_txp),
    .pcie_perstn       (~rst),   
    .sys_clk_gt_0 (sys_clk_gt),
    .sys_clk_0 (sys_clk)
  );


// Memory for ternary weights: 370*URAM
reg [11:0] uram_addr;
wire [53279:0] tweight; // only 128*1.6*260(256) useful
generate
    for(i=0;i<370;i=i+1)begin: gen_uram
        uram_basic uram_inst(
            .clk(clk),                 
            .en_a(1),                
            .en_b(1),                
            .rdb_wr_a(0),            
            .rdb_wr_b(0),            
            .addr_a(uram_addr),       
            .addr_b(uram_addr),      
            .din_a(0),        
            .din_b(0),        
            .dout_a(tweight[144*i+:72]),      
            .dout_b(tweight[144*i+72+:72])       
        );
    end
endgenerate

reg [11:0] uram_addr_1;
wire [53279:0] tweight_1; // only 128*1.6*260(256) useful
generate
    for(i=0;i<370;i=i+1)begin: gen_uram_1
        (*dont_touch="true"*)uram_basic uram_inst(
            .clk(clk),                 
            .en_a(1),                
            .en_b(1),                
            .rdb_wr_a(0),            
            .rdb_wr_b(0),            
            .addr_a(uram_addr_1),       
            .addr_b(uram_addr_1),      
            .din_a(0),        
            .din_b(0),        
            .dout_a(tweight_1[144*i+:72]),      
            .dout_b(tweight_1[144*i+72+:72])       
        );
    end
endgenerate

// Memory for Norm weights
wire [2047:0] weight_norm;
reg [5:0] addr_weight_norm;
(*dont_touch="true"*) bram_width_2048 bram_weightnorm_1k (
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
    .NUM_CORES(8),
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
    .weight_norm(weight_norm),
    .tweight_bus(tweight),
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
    .weight_norm (weight_norm),
    .output_data (add_norm_out),     // 256 * int8
    .out_valid   (add_norm_out_valid)  // asserted for 4 consecutive cycles
);

// sigmoid (implemented by BRAMs)
wire [2047:0] sigmoid_input;
reg [4:0] sigmoid_sel;
assign sigmoid_input=sigmoid_sel<22? BitLinear_out_reg[sigmoid_sel]:0;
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

localparam Out=13;
reg [4:0] counter_out; // output 32 cycles
// assign Norm_unit input
generate
    assign norm_input=(state==BitLinear_GRU)? input_activation :
                      (state==GRU_rest)? BitLinear2_input:
                      (state==BitLinear_GLU)? GLU_BitLinear_in:
                      (state==GLU_rest)? BitLinear_down_input:
                      4095'b0;
endgenerate




reg [3:0] TMM_out_cnt;
reg [1:0] BitLinear_cnt;
reg [2047:0] BitLinear_out_reg [0:21]; 

always @(posedge clk) begin
    if(state==IDLE) begin
        out_valid<=0;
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
        input_bram_addr<=0;
        TMM_out_cnt<=0;
        BitLinear_cnt<=0;
        dim_in<=0;
        dim_out<=0;
        for(j=0;j<4;j=j+1) Add_Norm_act_reg[j]<=0;
        if(in_valid) begin
            state<=BitLinear_GRU;
            xdma_we<=32'd0;
        end
        uram_addr<=0;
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
            uram_addr<=uram_addr+1;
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
                sigmoid_sel<=counter_GRU+4;
            end else if(counter_GRU>4 && counter_GRU<9) begin // sig1
                in_valid_gru<=0;
                sigmoid_sel<=counter_GRU-5;
            end else if(counter_GRU>10 && counter_GRU<15) begin // sig3
                sigmoid_sel<=counter_GRU-3;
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
            uram_addr<=uram_addr+1;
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
            uram_addr<=uram_addr+1;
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
                sigmoid_sel<=counter_GLU+11;
            end
            if(counter_GLU>1 && counter_GLU<13) begin // 3-13
                BitLinear_out1_index<=counter_GLU-2;
                BitLinear_out2_index<=counter_GLU+9;
            end
            uram_addr<=uram_addr+1;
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
                state<= Out;
                out_valid<=0;
                counter_out<=0;
                xdma_we<={32{1'b1}};
            end
        end else if(state==Out) begin
            counter_out<=counter_out+1;
            if(counter_out==0 && out_valid)begin
                out_valid<=0;
                state<=IDLE;
            end else begin
                out_valid<=1;
                output_activation<=Add_Norm_act_reg[counter_out/8][(counter_out%8)*256+:256];
                input_bram_addr<=input_bram_addr+1;
            end
        end
    end
end

endmodule