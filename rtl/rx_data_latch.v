`timescale 1ns / 1ps

module rx_data_latch (
    input  wire       clk_sys,    // Clock sistem 10 MHz
    input  wire       rst,        // Reset sinkron (active-high)
    input  wire [3:0] state,      // Status FSM saat ini
    input  wire       byte_done,  // Penanda akhir 8 bit data dari Modul 8
    input  wire [7:0] shift_reg,  // Register geser 8-bit dari Modul 7
    input  wire       sda_sample, // Bit LSB ke-8 hasil sampling dari Modul 9
    output reg  [7:0] rx_data     // Byte data bacaan 8-bit terkunci untuk host
);

    // Definisi parameter state pembacaan data dari slave
    localparam [3:0] ST_READ = 4'd6;

    // FC-10: Blok Sekuensial Pengunci Data Bacaan 8-bit
    always @(posedge clk_sys) begin
        if (rst) begin
            rx_data <= 8'd0;
        end else if ((state == ST_READ) && byte_done) begin
            rx_data <= {shift_reg[6:0], sda_sample};
        end else begin
            rx_data <= rx_data;
        end
    end

endmodule
