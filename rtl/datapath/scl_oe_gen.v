`timescale 1ns / 1ps

module scl_oe_gen (
    input  wire clk_sys,       // Clock sistem 10 MHz
    input  wire rst,           // Reset sinkron (active-high)
    input  wire scl_drive_low, // Kendali SCL dari FSM (1=tarik LOW, 0=lepas)
    output reg  scl_oe         // Output enable open-drain SCL teregister
);

    always @(posedge clk_sys) begin
        if (rst) begin
            scl_oe <= 1'b0;
        end else begin
            scl_oe <= scl_drive_low;
        end
    end

endmodule
