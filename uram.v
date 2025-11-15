module uram_basic (
    input wire clk,                 // 时钟信号
    input wire en_a,                // 端口 A 的使能信号
    input wire en_b,                // 端口 B 的使能信号
    input wire rdb_wr_a,            // 端口 A 的读/写选择
    input wire rdb_wr_b,            // 端口 B 的读/写选择
    input wire [22:0] addr_a,       // 端口 A 的地址输入
    input wire [22:0] addr_b,       // 端口 B 的地址输入
    input wire [71:0] din_a,        // 端口 A 的数据输入
    input wire [71:0] din_b,        // 端口 B 的数据输入
    output wire [71:0] dout_a,      // 端口 A 的数据输出
    output wire [71:0] dout_b       // 端口 B 的数据输出
);

    // 实例化 URAM288_BASE 原语，仅保留基础读写功能
    URAM288_BASE #(
        .BWE_MODE_A("PARITY_INTERLEAVED"),
        .BWE_MODE_B("PARITY_INTERLEAVED"),
        .RST_MODE_A("SYNC"),
        .RST_MODE_B("SYNC")
    ) URAM288_BASE_inst (
        .DOUT_A(dout_a),
        .DOUT_B(dout_b),
        .ADDR_A(addr_a),
        .ADDR_B(addr_b),
        .BWE_A(9'b111111111),       // 全字节写使能
        .BWE_B(9'b111111111),       // 全字节写使能
        .CLK(clk),
        .DIN_A(din_a),
        .DIN_B(din_b),
        .EN_A(en_a),
        .EN_B(en_b),
        .RDB_WR_A(rdb_wr_a),
        .RDB_WR_B(rdb_wr_b),
        .DBITERR_A(),               // 未使用的信号
        .DBITERR_B(),
        .SBITERR_A(),
        .SBITERR_B(),
        .INJECT_DBITERR_A(1'b0),
        .INJECT_DBITERR_B(1'b0),
        .INJECT_SBITERR_A(1'b0),
        .INJECT_SBITERR_B(1'b0),
        .OREG_CE_A(1'b0),
        .OREG_CE_B(1'b0),
        .OREG_ECC_CE_A(1'b0),
        .OREG_ECC_CE_B(1'b0),
        .RST_A(1'b0),               // 不使用复位信号
        .RST_B(1'b0),
        .SLEEP(1'b0)
    );

endmodule
