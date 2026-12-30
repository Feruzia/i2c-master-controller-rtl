`timescale 1ns / 1ps

module sda_oe_gen (
    input  wire [3:0] state,     // Status FSM saat ini
    input  wire [1:0] q_step,    // Indeks kuartal fase bit (0..3)
    input  wire [7:0] shift_reg, // Register geser 8-bit (MSB pada shift_reg[7])
    output reg        sda_oe     // Output enable open-drain SDA (1=tarik LOW, 0=lepas HIGH/Slave)
);

    // Definisi parameter state khusus kontrol SDA
    localparam [3:0] ST_START = 4'd1;
    localparam [3:0] ST_ADDR  = 4'd2;
    localparam [3:0] ST_WRITE = 4'd4;
    localparam [3:0] ST_STOP  = 4'd8;

    // FC-13: Blok Kombinasional Pembangkit Sinyal Open-Drain SDA
    always @(*) begin
        if (state == ST_START) begin
            sda_oe = (q_step != 2'd0);
        end else if ((state == ST_ADDR) || (state == ST_WRITE)) begin
            sda_oe = ~shift_reg[7];
        end else if (state == ST_STOP) begin
            sda_oe = (q_step != 2'd3);
        end else begin
            sda_oe = 1'b0;
        end
    end

endmodule
