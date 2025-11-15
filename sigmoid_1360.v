module sigmoid_2720(
    input clk,
    input rst,
    input in_valid,
    input [271:0] in_act, // int8 *34, input 16cycles
    input [11:0] dequant_factor,
    output reg out_valid,
    output [271:0] out_act  // int8 *34, output 16cycles
);
// dequantize
wire [19:0] dequant_result[0:33];
wire [11:0] deq_clamp_result[0:33];
genvar i1;
generate
    for (i1=0;i1<34;i1=i1+1) begin: gen_dequant_mul
        mult_gen_1 dequant_mul (
        .CLK(clk),  // input wire CLK
        .A(in_act[i1*8+:8]),      // input wire [7 : 0] A
        .B(dequant_factor),      // input wire [11 : 0] B
        .CE(in_valid),    // input wire CE
        .P(dequant_result[i1])      // output wire [19 : 0] P
        );
        assign deq_clamp_result[i1]=($signed(dequant_result[i1])>2047)? 2047:
                                 ($signed(dequant_result[i1])<-2048)? -2048:
                                 dequant_result[i1][11:0];
    end
endgenerate

wire [7:0] slope1;
wire [7:0] slope2;
wire [7:0] slope3;
wire [7:0] intercept1;
wire [7:0] intercept2;
wire [7:0] intercept3;
reg [11:0] sigmoid_input [0:33];
assign slope1=8'b00000011;
assign slope2=8'b00110111;
assign slope3=8'b00000011;
assign intercept1=8'b00011001;
assign intercept2=8'b10000000;
assign intercept3=8'b11100110;
reg mul_ena;
reg [7:0] slope [0:33];
reg [7:0] intercept [0:33];
wire [19:0] prod[0:33];
integer i;

genvar j;
generate
    for (j=0;j<34;j=j+1) begin: gen_sigmoid_mul
        sigmoid_mul sigmoid_mul_inst (
        .CLK(clk),  // input wire CLK
        .A(slope[j]),      // input wire [7 : 0] A
        .B(sigmoid_input[j]),      // input wire [11 : 0] B
        .CE(mul_ena),    // input wire CE
        .P(prod[j])      // output wire [19 : 0] P
        );
    end
endgenerate
generate
    for (j=0;j<34;j=j+1) begin: assign_out_act
        assign out_act[j*8+:7]=(prod[j][15:8]+intercept[j])>>1;
        assign out_act[j*8+8]=0;
    end
endgenerate
localparam IDLE=0;
localparam WORK=1;
reg state;
reg [4:0] counter_sigmoid;
always @(posedge clk) begin
    if(rst)begin
        out_valid<=0;
        counter_sigmoid<=0;
        mul_ena<=0;
        for(i=0;i<34;i=i+1)begin
            slope[i]<=0;
            intercept[i]<=0;
        end
        state<=IDLE;
    end
    case (state)
        IDLE: begin
            out_valid<=0;
            counter_sigmoid<=0;
            if(in_valid)begin
                state<=WORK;
            end
        end
        WORK: begin
            counter_sigmoid<=counter_sigmoid+1;
            // input:1~5
            if(counter_sigmoid<6)begin
                for(i=0;i<34;i=i+1)begin
                    sigmoid_input[i]<=deq_clamp_result[i];
                    if($signed(deq_clamp_result[i])<-512)begin // -8~-2
                        slope[i]<=slope1;
                        intercept[i]<=intercept1;
                    end else if($signed(deq_clamp_result[i])<512)begin // -2~2
                        slope[i]<=slope2;
                        intercept[i]<=intercept2;
                    end else begin // >2
                        slope[i]<=slope3;
                        intercept[i]<=intercept3;
                    end
                end
                mul_ena<=1;
            end else begin
                mul_ena<=0;
            end
            // collect output, 2~6
            if(counter_sigmoid>1)begin 
                if(counter_sigmoid==7)begin
                    state<=IDLE;
                    out_valid<=0;
                    counter_sigmoid<=0;
                end else begin
                    out_valid<=1;
                end
            end
        end
    endcase
end
endmodule
