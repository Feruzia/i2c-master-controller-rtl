`timescale 1ns / 1ps

module bidir_shift_reg (
    input  wire       clk_sys,    // Clock sistem 10 MHz
    input  wire       rst,        // Reset sinkron (active-high)
    input  wire [3:0] state,      // Status FSM saat ini
    input  wire [1:0] q_step,     // Indeks kuartal fase bit (0..3)
    input  wire [4:0] clk_cnt,    // Pencacah siklus dalam 1 kuartal (0..24)
    input  wire [2:0] bit_cnt,    // Indeks bit mundur (7..0)
    input  wire       bit_done,   // Strobe penanda akhir 1 periode bit
    input  wire [7:0] frame_mux,  // Byte paralel dari Modul 6
    input  wire       sda_sample, // Bit hasil sampling SDA saat mode Read
    output reg  [7:0] shift_reg   // Register geser 8-bit (MSB = shift_reg[7])
);

    // Definisi parameter state aktif untuk transmisi & penerimaan
    localparam [3:0] ST_ADDR  = 4'd2;
    localparam [3:0] ST_WRITE = 4'd4;
    localparam [3:0] ST_READ  = 4'd6;

    // FC-7: Blok Sekuensial Bidirectional Shift Register
    always @(posedge clk_sys) begin
        if (rst) begin
            shift_reg <= 8'd0;
        end else if (((state == ST_ADDR) || (state == ST_WRITE)) &&
                     (q_step == 2'd0) && (clk_cnt == 5'd0) && (bit_cnt == 3'd7)) begin
            shift_reg <= frame_mux;
        end else if (bit_done && (bit_cnt != 3'd0) &&
                     ((state == ST_ADDR) || (state == ST_WRITE) || (state == ST_READ))) begin
            if (state == ST_READ) begin
                shift_reg <= {shift_reg[6:0], sda_sample};
            end else begin
                shift_reg <= shift_reg << 1;
            end
        end else begin
            shift_reg <= shift_reg;
        end
    end

endmodule
