`timescale 1ns / 1ps

module trigger_edge_detector (
    input  wire clk_sys,     // Clock sistem 10 MHz (periode 100 ns)
    input  wire rst,         // Reset sinkron (active-high)
    input  wire start,       // Sinyal pemicu transaksi dari host
    output wire start_pulse  // Strobe 1 siklus clock saat rising edge start
);

    // Register internal penyimpan kondisi start pada 1 siklus sebelumnya (FC-1A)
    reg start_d;

    // FC-1A: Blok Sekuensial
    always @(posedge clk_sys) begin
        if (rst) begin
            start_d <= 1'b0;
        end else begin
            start_d <= start;
        end
    end

    // FC-1B: Blok Kombinasional
    assign start_pulse = start & ~start_d;

endmodule
