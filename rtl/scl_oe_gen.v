`timescale 1ns / 1ps

module scl_oe_gen (
    input  wire [3:0] state,  // Status FSM saat ini
    input  wire [1:0] q_step, // Indeks kuartal fase bit (0..3)
    output reg        scl_oe  // Output enable open-drain SCL (1=tarik LOW, 0=lepas HIGH)
);

    // Definisi parameter state khusus kontrol SCL
    localparam [3:0] ST_IDLE  = 4'd0;
    localparam [3:0] ST_START = 4'd1;
    localparam [3:0] ST_STOP  = 4'd8;

    // FC-12: Blok Kombinasional Pembangkit Sinyal Open-Drain SCL
    always @(*) begin
        if (state == ST_IDLE) begin
            scl_oe = 1'b0;
        end else if (state == ST_START) begin
            scl_oe = (q_step == 2'd3);
        end else if (state == ST_STOP) begin
            scl_oe = (q_step == 2'd0);
        end else begin
            scl_oe = (q_step == 2'd0) || (q_step == 2'd3);
        end
    end

endmodule
