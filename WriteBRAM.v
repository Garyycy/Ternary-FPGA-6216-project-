module WriteBRAM(
    input wire clk,
    input wire rst,
    input wire start,
    input [1023:0] vector_out,
    input [7:0] addra,
    output reg done
);
    reg [3:0] addr_counter;
    reg state;

    // BRAM signals
    wire [63:0] douta;
    wire [63:0] dina;
    reg wea;
    reg [7:0] addra_cur;
    reg [1023:0] vector_out_reg;
    // BRAM instance
    blk_mem_gen_0 out_mem (
        .clka(clk),
        .wea(wea),
        .addra(addra_cur),
        .dina(dina),
        .douta(douta)
    );

    // State encoding
    localparam IDLE = 0,
               WRITE = 1;

    // State machine
    assign dina=vector_out_reg[addr_counter*64 +: 64];
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            wea<=0;
            state <= IDLE;
            addr_counter <= 0;
            done <= 0;
        end else begin
            case (state)
                IDLE: begin
                    done<=0;
                    if (start) begin
                        wea<=1;
                        vector_out_reg<=vector_out;
                        addr_counter <= 0;
                        state <= WRITE;
                        addra_cur<=addra;
                    end
                end
                WRITE: begin
                    addra_cur<=addra_cur+64;
                    addr_counter <= addr_counter + 1;
                    if (addr_counter == 16) begin
                        state <= IDLE;
                        done<=1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
