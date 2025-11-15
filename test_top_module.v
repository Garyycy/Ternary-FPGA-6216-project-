module top_module(
    input clk,
    input start,
    input rst,
    output [479:0] dout_weightact
);
reg [6:0] addr;
reg wea;
wire [479:0] din_weightact;
assign din_weightact=addr;
reg [7:0] counter;
blk_mem_gen_0 your_instance_name (
    .clka(clk),    // input wire clka
    .ena(1),      // input wire ena
    .wea(wea),      // input wire [0 : 0] wea
    .addra(addr),  // input wire [6 : 0] addra
    .dina(din_weightact),    // input wire [479 : 0] dina
    .douta(dout_weightact)  // output wire [479 : 0] douta
);
always @(posedge clk) begin
    if(rst) begin
        addr<=0;
        wea<=0;
        counter<=0;
    end
    if(start)begin
        wea<=1;
        counter<=1;
    end
    if(counter>0)begin
        if(counter==68)begin
            counter<=69;
            wea<=0;
            addr<=0;
        end else if(addr==68)begin
            counter<=0;    
        end else begin
            addr<=addr+1;
            counter<=counter+1;
        end
    end
end
endmodule