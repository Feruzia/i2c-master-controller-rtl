`timescale 1ns / 1ps

module sda_sampler (
    input  wire       clk_sys,    // Clock sistem 10 MHz
    input  wire       rst,        // Reset sinkron (active-high)
    input  wire [3:0] state,      // Status FSM saat ini
    input  wire [1:0] q_step,     // Indeks kuartal fase bit (0..3)
    input  wire [4:0] clk_cnt,    // Pencacah siklus dalam 1 kuartal (0..24)
    input  wire       sda_sync_1, // Sinyal SDA tersinkronisasi dari Modul 2
    output reg        sda_sample  // Hasil pencuplikan SDA di tengah fase SCL tinggi
);

    // Definisi parameter state yang membutuhkan pembacaan SDA dari slave
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_READ      = 4'd6;

    // FC-9: Blok Sekuensial Mid-SCL Bus Sampler
    always @(posedge clk_sys) begin
        if (rst) begin
            sda_sample <= 1'b1;
        end else if (((state == ST_ADDR_ACK) || (state == ST_WRITE_ACK) || (state == ST_READ)) &&
                     (q_step == 2'd2) && (clk_cnt == 5'd0)) begin
            sda_sample <= sda_sync_1;
        end else begin
            sda_sample <= sda_sample;
        end
    end

endmodule
