`timescale 1ns / 1ps

module sda_oe_gen (
    input  wire       clk_sys,   // Clock sistem 10 MHz
    input  wire       rst,       // Reset sinkron (active-high)
    input  wire [1:0] sda_mode,  // Mode driver SDA dari FSM
    input  wire       shift_msb, // Bit MSB (shift_reg[7]) dari Modul 7
    output reg        sda_oe     // Output enable open-drain SDA teregister
);

    // Konstanta mode SDA (identik dengan Modul 5: i2c_ctrl_fsm)
    localparam [1:0] SDA_RELEASE   = 2'b00;
    localparam [1:0] SDA_DRIVE_LOW = 2'b01;
    localparam [1:0] SDA_SHIFT_MSB = 2'b10;

    always @(posedge clk_sys) begin
        if (rst) begin
            sda_oe <= 1'b0;
        end else begin
            case (sda_mode)
                SDA_RELEASE:   sda_oe <= 1'b0;
                SDA_DRIVE_LOW: sda_oe <= 1'b1;
                SDA_SHIFT_MSB: sda_oe <= ~shift_msb;
                default:       sda_oe <= 1'b0;
            endcase
        end
    end

endmodule
