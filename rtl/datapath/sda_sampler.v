`timescale 1ns / 1ps

module sda_sampler (
    input  wire clk_sys,    // Clock sistem 10 MHz
    input  wire rst,        // Reset sinkron (active-high)
    input  wire sample_en,  // Enable pencuplikan SDA dari Control Path
    input  wire sda_sync_1, // Sinyal SDA tersinkronisasi dari Modul 2
    output reg  sda_sample  // Hasil pencuplikan SDA di tengah fase SCL tinggi
);

    always @(posedge clk_sys) begin
        if (rst) begin
            sda_sample <= 1'b1;
        end else if (sample_en) begin
            sda_sample <= sda_sync_1;
        end
    end

endmodule
