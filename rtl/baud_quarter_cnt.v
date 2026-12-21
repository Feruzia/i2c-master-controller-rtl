`timescale 1ns / 1ps

module baud_quarter_cnt (
    input  wire       clk_sys,   // Clock sistem 10 MHz (periode 100 ns)
    input  wire       rst,       // Reset sinkron (active-high)
    input  wire [3:0] state,     // Status FSM saat ini
    output reg  [4:0] clk_cnt,   // Pencacah siklus dalam 1 kuartal (0..24)
    output reg  [1:0] q_step,    // Indeks kuartal fase bit (0..3)
    output wire       bit_done   // Pulsa 1 siklus di akhir kuartal ke-4 (100 kHz)
);

    // Parameter state idle FSM
    localparam [3:0] ST_IDLE = 4'd0;

    // Sinyal internal enable timer (FC-4A)
    wire timer_en;

    // FC-4A: Blok Kombinasional timer_en
    assign timer_en = (state != ST_IDLE);

    // FC-4B: Blok Sekuensial clk_cnt (Modulo-25)
    always @(posedge clk_sys) begin
        if (rst) begin
            clk_cnt <= 5'd0;
        end else if (!timer_en) begin
            clk_cnt <= 5'd0;
        end else if (clk_cnt == 5'd24) begin
            clk_cnt <= 5'd0;
        end else begin
            clk_cnt <= clk_cnt + 5'd1;
        end
    end

    // FC-4C: Blok Sekuensial q_step (Modulo-4)
    always @(posedge clk_sys) begin
        if (rst) begin
            q_step <= 2'd0;
        end else if (!timer_en) begin
            q_step <= 2'd0;
        end else if (clk_cnt == 5'd24) begin
            if (q_step == 2'd3) begin
                q_step <= 2'd0;
            end else begin
                q_step <= q_step + 2'd1;
            end
        end
    end

    // FC-4D: Blok Kombinasional bit_done
    assign bit_done = (q_step == 2'd3) && (clk_cnt == 5'd24);

endmodule
