`timescale 1ns/1ps
module BitLinear #(
    parameter integer NUM_CORES      = 8,
    parameter integer ACT_WORD_BITS  = 2048,
    parameter integer NORM_IN_BITS   = 4096,
    parameter integer NORM_W_BITS    = 2048,
    parameter integer TMM_W_BITS     = 6656,
    parameter integer TMM_OUT_BITS   = 128,
    parameter integer BRAM_ADDR_W    = 6
) (
    input  wire                         clk,
    input  wire                         rst,
    input  wire                         start,

    input  wire [NORM_IN_BITS-1:0]      input_data,
    input  wire [NORM_W_BITS-1:0]       weight_norm,

    input  wire [NUM_CORES*TMM_W_BITS-1:0]               tweight_bus,
    input  wire [3:0]                   dim_in,
    input  wire [3:0]                   dim_out,

    output wire [2*NUM_CORES*TMM_OUT_BITS-1:0] out_activation,
    output reg                          out_valid
);
    // states
    localparam [2:0]
        S_IDLE         = 3'd0,
        S_NORM_WAIT    = 3'd1,
        S_WRITE        = 3'd2,
        S_PREP_COMPUTE = 3'd3,
        S_COMPUTE      = 3'd4;

    // control regs
    reg [2:0] state, state_n;

    reg [3:0] dim_in_reg,  dim_in_reg_n;
    reg [3:0] dim_out_reg, dim_out_reg_n;

    reg [3:0] wr_cnt,  wr_cnt_n;
    reg [3:0] cyc_cnt, cyc_cnt_n;
    reg [3:0] rpt_cnt, rpt_cnt_n;
    reg [3:0] out_cnt, out_cnt_n;

    reg [BRAM_ADDR_W-1:0] rd_addr, rd_addr_n;
    reg [7:0]             counter_to_tmm, counter_to_tmm_n;

    // bram write
    reg                    wea_bram;
    reg [BRAM_ADDR_W-1:0]  addr_bram;

    // norm data latch for BRAM
    reg [ACT_WORD_BITS-1:0] norm_out_reg;

    // rmsnorm
    wire [ACT_WORD_BITS-1:0] norm_out_w;
    wire                     norm_out_valid;

    RMSNorm_1k u_rmsnorm (
        .clk         (clk),
        .rst         (rst),
        .start       (start),
        .input_data  (input_data),
        .dim_in      (dim_in),
        .weight_norm (weight_norm),
        .output_data (norm_out_w),
        .out_valid   (norm_out_valid)
    );

    // 16 BRAM copies
    wire [NUM_CORES*ACT_WORD_BITS-1:0] bram_dout_bus;

    genvar gi;
    generate
        for (gi = 0; gi < NUM_CORES; gi = gi + 1) begin : GEN_BRAM
            bram_width_2048 bram_inst (
                .clka  (clk),
                .ena   (1'b1),
                .wea   (wea_bram),
                .addra (addr_bram),
                .dina  (norm_out_reg),
                .douta (bram_dout_bus[gi*ACT_WORD_BITS +: ACT_WORD_BITS])
            );
        end
    endgenerate

    // 16 TMM cores
    wire [NUM_CORES*TMM_OUT_BITS-1:0] tmm_out_bus;
    wire accum;
    assign accum = (counter_to_tmm>8 && (counter_to_tmm-8)%dim_in_reg);


    generate
        for (gi = 0; gi < NUM_CORES; gi = gi + 1) begin : GEN_TMM
            wire [ACT_WORD_BITS-1:0] tmm_in_i;
            wire [TMM_W_BITS-1:0]    tweight_i;
            assign tweight_i = tweight_bus[gi*TMM_W_BITS +: TMM_W_BITS];
            assign tmm_in_i  = (state == S_COMPUTE)
                             ? bram_dout_bus[gi*ACT_WORD_BITS +: ACT_WORD_BITS]
                             : {ACT_WORD_BITS{1'b0}};

            TMM_core u_tmm_core (
                .clk        (clk),
                .accum  (accum),
                .TMM_input  (tmm_in_i),
                .tweight    (tweight_i),
                .TMM_output (tmm_out_bus[gi*TMM_OUT_BITS +: TMM_OUT_BITS])
            );
        end
    endgenerate

    // big output register (do not reset to save logic)
    reg [2*NUM_CORES*TMM_OUT_BITS-1:0] out_activation_r;
    reg [2*NUM_CORES*TMM_OUT_BITS-1:0] out_activation_r_n;
    assign out_activation = out_activation_r;

    // out_valid as reg with next
    reg out_valid_n;

    // next calc helper
    reg [3:0] cyc_next;
    reg [3:0] rpt_next;

    //----------------------------------------------------------------
    // combinational next-state
    //----------------------------------------------------------------
    always @* begin
        // default hold
        state_n           = state;
        dim_in_reg_n      = dim_in_reg;
        dim_out_reg_n     = dim_out_reg;
        wr_cnt_n          = wr_cnt;
        cyc_cnt_n         = cyc_cnt;
        rpt_cnt_n         = rpt_cnt;
        rd_addr_n         = rd_addr;
        counter_to_tmm_n  = counter_to_tmm;
        out_cnt_n         = out_cnt;
        out_valid_n       = out_valid;
        out_activation_r_n= out_activation_r;

        wea_bram  = 1'b0;
        addr_bram = {BRAM_ADDR_W{1'b0}};

        case (state)
            S_IDLE: begin
                out_valid_n = 1'b0;
                out_cnt_n   = 4'd0;
                if (start) begin
                    state_n       = S_NORM_WAIT;
                    dim_in_reg_n  = dim_in;
                    dim_out_reg_n = dim_out;
                end
            end

            S_NORM_WAIT: begin
                if (norm_out_valid) begin
                    state_n  = S_WRITE;
                    wr_cnt_n = 4'd0;
                end
            end

            S_WRITE: begin
                addr_bram = {{(BRAM_ADDR_W-4){1'b0}}, wr_cnt};
                wea_bram  = 1'b1;
                if (wr_cnt == dim_in_reg - 1) begin
                    state_n          = S_PREP_COMPUTE;
                    wr_cnt_n         = 4'd0;
                    cyc_cnt_n        = 4'd0;
                    rpt_cnt_n        = 4'd0;
                    rd_addr_n        = {BRAM_ADDR_W{1'b0}};
                    counter_to_tmm_n = 8'd0;
                    out_cnt_n        = 4'd0;
                end else begin
                    wr_cnt_n = wr_cnt + 1'b1;
                end
            end

            S_PREP_COMPUTE: begin
                addr_bram = rd_addr;
                state_n   = S_COMPUTE;
            end

            S_COMPUTE: begin
                addr_bram = rd_addr;

                cyc_next = cyc_cnt;
                rpt_next = rpt_cnt;

                // fire output on this cycle
                if (counter_to_tmm>=9) begin
                    if((counter_to_tmm-7)%dim_in_reg==0) begin
                        if(out_cnt%2==1) begin
                            out_valid_n       = 1'b1;
                            out_activation_r_n[NUM_CORES*TMM_OUT_BITS*2-1:NUM_CORES*TMM_OUT_BITS]= tmm_out_bus;
                        end else begin
                            out_activation_r_n[NUM_CORES*TMM_OUT_BITS-1:0]=tmm_out_bus;
                        end
                        out_cnt_n         = out_cnt + 1'b1;
                    end else begin
                        out_valid_n       = 1'b0;
                    end
                end else begin
                    out_valid_n = 1'b0;
                end

                // update cyc/rpt
                if (cyc_cnt == dim_in_reg - 1) begin
                    cyc_next = 4'd0;
                    if (rpt_cnt != dim_out_reg*2 - 1) begin
                        rpt_next = rpt_cnt + 1'b1;
                    end
                end else begin
                    cyc_next = cyc_cnt + 1'b1;
                end

                rd_addr_n        = {{(BRAM_ADDR_W-4){1'b0}}, cyc_next};
                cyc_cnt_n        = cyc_next;
                rpt_cnt_n        = rpt_next;

                // done
                if (out_cnt == dim_out_reg*2) begin
                    state_n    = S_IDLE;
                    out_cnt_n  = 4'd0;
                    out_valid_n= 1'b0;
                    counter_to_tmm_n = 0;
                end else begin
                    counter_to_tmm_n = counter_to_tmm + 1;
                end
            end

            default: begin
                state_n = S_IDLE;
            end
        endcase
    end

    //----------------------------------------------------------------
    // sequential
    //----------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state          <= S_IDLE;
            dim_in_reg     <= 4'd0;
            dim_out_reg    <= 4'd0;
            wr_cnt         <= 4'd0;
            cyc_cnt        <= 4'd0;
            rpt_cnt        <= 4'd0;
            rd_addr        <= {BRAM_ADDR_W{1'b0}};
            counter_to_tmm <= 4'd0;
            out_valid      <= 1'b0;
            out_cnt        <= 4'd0;
            // out_activation_r not reset on purpose
            // norm_out_reg not reset on purpose
        end else begin
            state          <= state_n;
            dim_in_reg     <= dim_in_reg_n;
            dim_out_reg    <= dim_out_reg_n;
            wr_cnt         <= wr_cnt_n;
            cyc_cnt        <= cyc_cnt_n;
            rpt_cnt        <= rpt_cnt_n;
            rd_addr        <= rd_addr_n;
            counter_to_tmm <= counter_to_tmm_n;
            out_valid      <= out_valid_n;
            out_cnt        <= out_cnt_n;
            out_activation_r <= out_activation_r_n;
            if (norm_out_valid) begin
                norm_out_reg <= norm_out_w;
            end
        end
    end

endmodule