module ReadBRAM(
    input wire clk,
    input wire rst,
    input wire start,
    input [7:0] addra,
    output reg done,
    output reg [1023:0] vector_in
);
    reg [3:0] addr_counter;
    reg state;

    // BRAM signals
    wire [63:0] douta;
    reg [7:0] addra_cur;

    // BRAM instance
    blk_mem_gen_0 in_mem (
        .clka(clk),
        .wea(0),
        .addra(addra_cur),
        .dina(0),
        .douta(douta)
    );

    // State encoding
    localparam IDLE = 0,
               READ = 1;

    // State machine
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            addr_counter <= 0;
            vector_in <= 0;
            done <= 0;
        end else begin
            case (state)
                IDLE: begin
                    done<=0;
                    if (start) begin
                        addr_counter <= 0;
                        vector_in <= 0;
                        state <= READ;
                        addra_cur<=addra;
                    end
                end
                READ: begin
                    addra_cur<=addra_cur+64;
                    vector_in[addr_counter*64 +: 64] <= douta;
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
