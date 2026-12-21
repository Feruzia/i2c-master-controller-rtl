`timescale 1ns / 1ps

module bit_byte_cnt (
    input  wire       clk_sys,   // Clock sistem 10 MHz
    input  wire       rst,       // Reset sinkron (active-high)
    input  wire [3:0] state,     // Status FSM saat ini
    input  wire       bit_done,  // Penanda akhir 1 periode bit dari Modul 4
    output reg  [2:0] bit_cnt,   // Pencacah indeks bit mundur (7..0, MSB-first)
    output wire       byte_done  // Strobe 1 siklus saat 8 bit (1 byte) selesai
);

    // Definisi parameter state transfer 8-bit
    localparam [3:0] ST_ADDR  = 4'd2;
    localparam [3:0] ST_WRITE = 4'd4;
    localparam [3:0] ST_READ  = 4'd6;

    // FC-8A: Blok Sekuensial bit_cnt (Pencacah Mundur 7..0)
    always @(posedge clk_sys) begin
        if (rst) begin
            bit_cnt <= 3'd7;
        end else if ((state == ST_ADDR) || (state == ST_WRITE) || (state == ST_READ)) begin
            if (bit_done && (bit_cnt != 3'd0)) begin
                bit_cnt <= bit_cnt - 3'd1;
            end else begin
                bit_cnt <= bit_cnt;
            end
        end else begin
            bit_cnt <= 3'd7;
        end
    end

    // FC-8B: Blok Kombinasional byte_done
    assign byte_done = (bit_cnt == 3'd0) && bit_done;

endmodule
