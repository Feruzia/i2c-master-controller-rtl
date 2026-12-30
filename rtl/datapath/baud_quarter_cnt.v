`timescale 1ns / 1ps

module baud_quarter_cnt (
    input  wire       clk_sys,  // Clock sistem 10 MHz (periode 100 ns)
    input  wire       rst,      // Reset sinkron (active-high)
    input  wire       timer_en, // Enable pencacah waktu dari Control Path
    output reg  [1:0] q_step,   // Indeks kuartal fase bit (0..3)
    output wire       q2_start, // Strobe awal kuartal Q2 (siklus ke-50)
    output wire       bit_done  // Strobe akhir kuartal Q3 (siklus ke-99)
);

    reg [4:0] clk_cnt;

    // Pencacah siklus dalam 1 kuartal (modulo-25: 0..24)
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

    // Pencacah kuartal fase bit (modulo-4: 0..3)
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

    assign q2_start = timer_en && (q_step == 2'd2) && (clk_cnt == 5'd0);
    assign bit_done = timer_en && (q_step == 2'd3) && (clk_cnt == 5'd24);

endmodule
