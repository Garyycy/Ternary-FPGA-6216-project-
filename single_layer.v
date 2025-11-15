module single_layer(
    input wire [9:0] addr, // BRAM address for 
    input wire start, 
    input wire clk, 
    output reg [1024*32-1:0] out 
);
    reg [1023:0] res;
    reg [1023:0] x_out_1; 
    reg [1023:0] x_out_2; 
    reg [1023:0] x_out_3; 
    reg [1023:0] ht;
    reg [1023:0] ht_past;
    
    // initialize
    always @(posedge start) begin
        res <= x; // store the original values as residuals
        x_out_1 <=x;
        x_out_2 <=1024'b0;
        x_out_3 <=1024'b0;
        ht <=1024'b0;
    end
    
    // ternary attn, attn_norm can be fused into attn
    attn_module attn (
        .x(x_out_1),
        .ht_past(ht_past),
        .ht(ht),
        .ot(x_out_2)
    );
    always @(posedge clk) begin
        ht_past<=ht;
    end

    // ternary mlp, mlp_norm can be fused into mlp
    mlp_module mlp(
        .x(x_out_2),
        .dt(x_out_3)
    );
    
    // add res
    always @(posedge clk) begin
        out<=x_out_3+res;
    end

endmodule
