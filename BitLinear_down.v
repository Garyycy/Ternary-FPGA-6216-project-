module BitLinear_down(
    input clk,
    input start,
    input [1119:0] act_in, // 70*int 16
    input [559:0] weight_norm, //70*int8
    output out_valid,
    output [7999:0] act_out // 1000*int8
);
    wire [1999:0] act_out_wire;
    reg [4:0] out_counter;
    wire [159:0] RMS_out; //20*int8
    reg [159:0] RMS_out_reg; //20*int8
    wire [719:0] TMM_input; // 20/2*int8*9,pre calculate
    genvar i; 
    generate
        for(i=0;i<10;i=i+1)begin: pre_cal
            assign TMM_input[i*8+:8]=RMS_out_reg[i*16+:8]+RMS_out_reg[i*16+8+:8];
            assign TMM_input[i*8+80+:8]=RMS_out_reg[i*16+:8];
            assign TMM_input[i*8+160+:8]=RMS_out_reg[i*16+:8]-RMS_out_reg[i*16+8+:8];
            assign TMM_input[i*8+240+:8]=RMS_out_reg[i*16+8+:8];
            assign TMM_input[i*8+320+:8]=0;
            assign TMM_input[i*8+400+:8]=-RMS_out_reg[i*16+8+:8];
            assign TMM_input[i*8+480+:8]=-RMS_out_reg[i*16+:8]+RMS_out_reg[i*16+8+:8];
            assign TMM_input[i*8+560+:8]=-RMS_out_reg[i*16+:8];
            assign TMM_input[i*8+640+:8]=RMS_out_reg[i*16+:8]-RMS_out_reg[i*16+8+:8];
        end
    endgenerate
    wire out_valid_RMS;
    reg TMM;
    reg [4:0] counter_TMM;
    assign out_valid=(counter_TMM==6) && (out_counter!=0);
    reg [4:0] buffer_sel;
    reg TMM_start;
    wire [32111:0] tweight; // only 32000 useful

    (*dont_touch="true"*)RMSNorm_2800 rmsnorm_inst(
        .clk(clk),
        .start(start),
        .input_data(act_in),
        .weight_norm(weight_norm),
        .output_data(RMS_out),
        .out_valid(out_valid_RMS)
    );
    // tweight URAM: 223*URAM, bw=32000b
    reg [11:0] uram_addr;
    generate
        for(i=0;i<223;i=i+1)begin: gen_uram
            (*dont_touch="true"*)uram_basic uram_inst(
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
    generate
        for (i = 0; i < 1000; i = i + 1) begin : gen_TerMM
            (*dont_touch="true"*) TerMM_20 TerMM_inst (
                .clk(clk),
                .rst(rst),
                .start(out_valid_RMS),
                .counter(counter_TMM),
                .input_data(TMM_input),
                .ter_weight(tweight[i*112+:112]),
                .output_data_reg(act_out[i*8+:8])
            );
        end
    endgenerate
    always @(posedge clk) begin
        if(out_valid_RMS)begin
            TMM<=1;
            counter_TMM<=0;
            RMS_out_reg<=RMS_out;
        end
        if(TMM)begin // TMM start
            if(counter_TMM<39)counter_TMM<=counter_TMM+1; // 40 cycles/ite
            else counter_TMM<=0;
            uram_addr<=uram_addr+1;
            if(counter_TMM==6) begin // to be set
                if(out_counter>0) begin
                    act_out<=act_out_wire;
                end
                if(out_counter<3)begin 
                    out_counter<=out_counter+1;
                end else begin
                    out_counter<=0;
                    TMM<=0;
                end
            end
        end
    end
endmodule