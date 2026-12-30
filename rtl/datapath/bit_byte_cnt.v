`timescale 1ns / 1ps

module bit_byte_cnt (
    input  wire clk_sys,  // Clock sistem 10 MHz
    input  wire rst,      // Reset sinkron (active-high)
    input  wire cnt_load, // Muat nilai awal bit_cnt <= 3'd7
    input  wire cnt_en,   // Izinkan hitung mundur & gate byte_done
    input  wire bit_done, // Penanda akhir 1 periode bit dari Modul 4
    output wire byte_done // Strobe 1 siklus saat bit ke-0 selesai
);

    reg [2:0] bit_cnt;

    always @(posedge clk_sys) begin
        if (rst) begin
            bit_cnt <= 3'd7;
        end else if (cnt_load) begin
            bit_cnt <= 3'd7;
        end else if (cnt_en && bit_done && (bit_cnt != 3'd0)) begin
            bit_cnt <= bit_cnt - 3'd1;
        end
    end

    assign byte_done = cnt_en && bit_done && (bit_cnt == 3'd0);

endmodule
