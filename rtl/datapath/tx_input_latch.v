`timescale 1ns / 1ps

module tx_input_latch (
    input  wire       clk_sys,     // Clock sistem 10 MHz (periode 100 ns)
    input  wire       rst,         // Reset sinkron (active-high)
    input  wire       latch_en,    // Enable pengunci masukan dari Control Path
    input  wire [6:0] addr,        // Alamat slave 7-bit dari host
    input  wire       rw,          // Arah transfer (0 = Write, 1 = Read)
    input  wire [7:0] tx_data,     // Data 8-bit yang akan dikirim ke slave
    output reg  [6:0] addr_reg,    // Register alamat terkunci
    output reg        rw_reg,      // Register arah transfer terkunci
    output reg  [7:0] tx_data_reg  // Register data kirim terkunci
);

    always @(posedge clk_sys) begin
        if (rst) begin
            addr_reg    <= 7'd0;
            rw_reg      <= 1'b0;
            tx_data_reg <= 8'd0;
        end else if (latch_en) begin
            addr_reg    <= addr;
            rw_reg      <= rw;
            tx_data_reg <= tx_data;
        end
    end

endmodule
