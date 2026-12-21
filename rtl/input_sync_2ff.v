`timescale 1ns / 1ps

module input_sync_2ff (
    input  wire clk_sys,    // Clock sistem 10 MHz (periode 100 ns)
    input  wire rst,        // Reset sinkron (active-high)
    input  wire sda_in,     // Sinyal masukan asinkron dari pin SDA eksternal
    output reg  sda_sync_1  // Keluaran tersinkronisasi 2 tahap (menuju bus sampler)
);

    // Register tahap pertama (internal)
    reg sda_sync_0;

    // FC-2: Blok Sekuensial 2-FF Synchronizer
    always @(posedge clk_sys) begin
        if (rst) begin
            sda_sync_0 <= 1'b1;
            sda_sync_1 <= 1'b1;
        end else begin
            sda_sync_0 <= sda_in;
            sda_sync_1 <= sda_sync_0;
        end
    end

endmodule
