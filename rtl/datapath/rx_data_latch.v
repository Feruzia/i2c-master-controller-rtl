`timescale 1ns / 1ps

module rx_data_latch (
    input  wire       clk_sys,       // Clock sistem 10 MHz
    input  wire       rst,           // Reset sinkron (active-high)
    input  wire       rx_capture_en, // Enable tangkap byte baca dari Control Path
    input  wire [6:0] shift_reg_low, // 7 bit atas hasil geser (shift_reg[6:0])
    input  wire       sda_sample,    // Bit LSB ke-8 hasil sampling dari Modul 9
    output reg  [7:0] rx_data        // Byte data bacaan 8-bit terkunci untuk host
);

    always @(posedge clk_sys) begin
        if (rst) begin
            rx_data <= 8'd0;
        end else if (rx_capture_en) begin
            rx_data <= {shift_reg_low, sda_sample};
        end
    end

endmodule
