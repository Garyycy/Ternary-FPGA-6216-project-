module gru(
    input clk,
    input in_valid,
    input [2047:0] sigmoid_output,
    input [2047:0] BitLinear_out2,
    output reg out_valid,
    output [2047:0] gru_out // 256*int8
);
localparam IDLE=0;
localparam WORK=1;
reg [1:0] state=0;

wire [2047:0] dotmul_out1;
wire [2047:0] dotmul_out3;

reg [2047:0] ht_input;
wire [2047:0] ht_output;
reg [4:0] counter_global;
reg [2047:0] dotmul2_input2;
wire [2047:0] dotmul3_input1;
wire [2047:0] ct_in;

(*dont_touch="true"*) dotmul dotmul_inst1 (
    .clk(clk),
    .in1(sigmoid_output),
    .in2(ht_output),
    .out(dotmul_out1)
);

(*dont_touch="true"*) dotmul dotmul_inst2 (
    .clk(clk),
    .in1(sigmoid_output),
    .in2(dotmul2_input2),
    .out(ct_in)
);

// BRAM for ht
reg ht_wea;
reg [5:0] ht_addr;

(*dont_touch="true"*) bram_width_2048 bram_ht_inst  (
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(ht_wea),      // input wire [0 : 0] wea
    .addra(ht_addr),  // input wire [5 : 0] addra
    .dina(ht_input),    // input wire [2047 : 0] dina
    .douta(ht_output)  // output wire [2047 : 0] douta
);

// BRAM for ct
reg ct_wea;
reg [5:0] ct_addr;
wire [2047:0] ct_out;
(*dont_touch="true"*) bram_width_2048 bram_ct_inst  (
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(ct_wea),      // input wire [0 : 0] wea
    .addra(ct_addr),  // input wire [5 : 0] addra
    .dina(ct_in),    // input wire [2047 : 0] dina
    .douta(ct_out)  // output wire [2047 : 0] douta
);


// assign dotmul3_input1=1-ft, every digit is ~
genvar i1;
generate
    for (i1=0;i1<256;i1=i1+1) begin: gen_reverse_and_add
        assign dotmul3_input1[i1*8+:8]=8'b01111111-sigmoid_output[i1*8+:8];
    end
endgenerate

(*dont_touch="true"*) dotmul dotmul_inst3 (
    .clk(clk),
    .in1(dotmul3_input1),
    .in2(ct_out),
    .out(dotmul_out3)
);

(*dont_touch="true"*) dotmul dotmul_inst4 (
    .clk(clk),
    .in1(ht_output),
    .in2(sigmoid_output),
    .out(gru_out)
);

integer i;
always @(posedge clk) begin
    case(state)
        IDLE: begin
            counter_global<=0;
            out_valid<=0;
            if(in_valid)begin
                state<=WORK;
            end
        end
        WORK: begin
            counter_global<=counter_global+1;
            dotmul2_input2<=BitLinear_out2;
            if(counter_global>0 && counter_global<5)begin // dotmul2 output 1~4
                ct_wea<=1;
                ct_addr<=counter_global;
            end else if(counter_global>4 && counter_global<9) begin // 5-8
                ct_wea<=0;
                ct_addr<=counter_global-4;
                ht_wea<=0;
                ht_addr<=counter_global-4;
            end
            // ht update
            if(counter_global>7 && counter_global<12)begin // 8-11
                for(i=0;i<256;i=i+1)begin
                    ht_input[i*8+:8]<=dotmul_out1[i*8+:8]+dotmul_out3[i*8+:8];
                end
                ht_wea<=1;
                ht_addr<=counter_global-7; 
            end else if(counter_global>11 && counter_global<16) begin // 12-15
                ht_wea<=0;
                ht_addr<=counter_global-11;
            end
            if(counter_global==11) out_valid<=1;
            else out_valid<=0;

            if(counter_global==16)begin
                state<=IDLE;
                out_valid<=0;
            end
        end
    endcase
    
end
endmodule
