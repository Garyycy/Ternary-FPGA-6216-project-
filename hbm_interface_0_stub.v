module hbm_interface_0_stub (
    input  wire        hbm_clk,
    input  wire        axi_clk,
    input  wire [16:0] raddr,
    input  wire        read_en,
    output reg  [255:0] out_data_0,
    output reg  [255:0] out_data_1,
    output reg  [255:0] out_data_2,
    output reg  [255:0] out_data_3,
    output reg  [255:0] out_data_4,
    output reg  [255:0] out_data_5,
    output reg  [255:0] out_data_6,
    output reg  [255:0] out_data_7,
    output reg  [255:0] out_data_8,
    output reg  [255:0] out_data_9,
    output reg  [255:0] out_data_10,
    output reg  [255:0] out_data_11,
    output reg  [255:0] out_data_12,
    output reg  [255:0] out_data_13,
    output reg  [255:0] out_data_14,
    output reg  [255:0] out_data_15,
    output reg  [15:0]  rvalid
);

    always @(posedge axi_clk) begin
        if (read_en) begin
            // 每个通道输出 256'b1
            out_data_0  <= {256{1'b1}};
            out_data_1  <= {256{1'b1}};
            out_data_2  <= {256{1'b1}};
            out_data_3  <= {256{1'b1}};
            out_data_4  <= {256{1'b1}};
            out_data_5  <= {256{1'b1}};
            out_data_6  <= {256{1'b1}};
            out_data_7  <= {256{1'b1}};
            out_data_8  <= {256{1'b1}};
            out_data_9  <= {256{1'b1}};
            out_data_10 <= {256{1'b1}};
            out_data_11 <= {256{1'b1}};
            out_data_12 <= {256{1'b1}};
            out_data_13 <= {256{1'b1}};
            out_data_14 <= {256{1'b1}};
            out_data_15 <= {256{1'b1}};
            rvalid      <= 16'hFFFF; // 全通道有效
        end else begin
            rvalid <= 16'h0000;
        end
    end

endmodule