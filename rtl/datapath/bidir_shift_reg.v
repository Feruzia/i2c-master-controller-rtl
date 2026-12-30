`timescale 1ns / 1ps

module bidir_shift_reg (
    input  wire       clk_sys,    // Clock sistem 10 MHz
    input  wire       rst,        // Reset sinkron (active-high)
    input  wire       load_en,    // Enable muat paralel frame_mux
    input  wire       shift_en,   // Enable geser kiri 1 bit
    input  wire       rx_mode,    // 0 = geser masuk 1'b0 (TX), 1 = sda_sample (RX)
    input  wire [7:0] frame_mux,  // Byte paralel dari Modul 6
    input  wire       sda_sample, // Bit hasil sampling SDA saat mode Read
    output reg  [7:0] shift_reg   // Register geser 8-bit (MSB = shift_reg[7])
);

    always @(posedge clk_sys) begin
        if (rst) begin
            shift_reg <= 8'd0;
        end else if (load_en) begin
            shift_reg <= frame_mux;
        end else if (shift_en) begin
            shift_reg <= {shift_reg[6:0], (rx_mode ? sda_sample : 1'b0)};
        end
    end

endmodule
