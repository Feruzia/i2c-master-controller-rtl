`timescale 1ns / 1ps

module host_status_flags (
    input  wire clk_sys,     // Clock sistem 10 MHz
    input  wire rst,         // Reset sinkron (active-high)
    input  wire latch_en,    // Strobe mulai transaksi dari FSM
    input  wire done_set,    // Strobe akhir ST_STOP dari FSM
    input  wire ack_err_set, // Strobe deteksi NACK dari FSM
    output reg  busy,        // Flag sibuk teregister (bebas glitch)
    output reg  done,        // Strobe 1 siklus saat transaksi selesai
    output reg  ack_error    // Flag sticky NACK error pada fase ACK
);

    // Register busy: rst > latch_en (set) > done_set (clear) > hold
    always @(posedge clk_sys) begin
        if (rst) begin
            busy <= 1'b0;
        end else if (latch_en) begin
            busy <= 1'b1;
        end else if (done_set) begin
            busy <= 1'b0;
        end
    end

    // Register done: berdiri sendiri, strobe tepat 1 siklus
    always @(posedge clk_sys) begin
        if (rst) begin
            done <= 1'b0;
        end else begin
            done <= done_set;
        end
    end

    // Register ack_error: sticky; rst > latch_en (clear) > ack_err_set (set) > hold
    always @(posedge clk_sys) begin
        if (rst) begin
            ack_error <= 1'b0;
        end else if (latch_en) begin
            ack_error <= 1'b0;
        end else if (ack_err_set) begin
            ack_error <= 1'b1;
        end
    end

endmodule
