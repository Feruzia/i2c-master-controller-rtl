`timescale 1ns / 1ps

module tx_input_latch (
    input  wire       clk_sys,     // Clock sistem 10 MHz (periode 100 ns)
    input  wire       rst,         // Reset sinkron (active-high)
    input  wire [3:0] state,       // Status FSM saat ini
    input  wire [1:0] q_step,      // Indeks kuartal fase bit (0..3)
    input  wire [4:0] clk_cnt,     // Pencacah siklus dalam 1 kuartal (0..24)
    input  wire [6:0] addr,        // Alamat slave 7-bit dari host
    input  wire       rw,          // Arah transfer (0 = Write, 1 = Read)
    input  wire [7:0] tx_data,     // Data 8-bit yang akan dikirim ke slave
    output reg  [6:0] addr_reg,    // Register alamat terkunci
    output reg        rw_reg,      // Register arah transfer terkunci
    output reg  [7:0] tx_data_reg  // Register data kirim terkunci
);

    // Parameter state FSM (sesuai standar 9 state I2C Master)
    localparam [3:0] ST_START = 4'd1;

    // FC-3: Blok Sekuensial Pengunci Masukan Transaksi
    always @(posedge clk_sys) begin
        if (rst) begin
            addr_reg    <= 7'd0;
            rw_reg      <= 1'b0;
            tx_data_reg <= 8'd0;
        end else if ((state == ST_START) && (q_step == 2'd0) && (clk_cnt == 5'd0)) begin
            addr_reg    <= addr;
            rw_reg      <= rw;
            tx_data_reg <= tx_data;
        end
    end

endmodule
