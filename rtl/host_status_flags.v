`timescale 1ns / 1ps

module host_status_flags (
    input  wire       clk_sys,    // Clock sistem 10 MHz
    input  wire       rst,        // Reset sinkron (active-high)
    input  wire [3:0] state,      // Status FSM saat ini
    input  wire       bit_done,   // Penanda akhir 1 periode bit
    input  wire       sda_sample, // Hasil pencuplikan ACK/NACK dari Modul 9
    output wire       busy,       // Flag sibuk kombinasional (1 jika tidak IDLE)
    output reg        ack_error,  // Flag sticky NACK error pada fase ACK
    output reg        done        // Pulsa 1 siklus clock saat transaksi selesai
);

    // Definisi parameter state FSM yang relevan
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_STOP      = 4'd8;

    // FC-11A: Blok Kombinasional busy
    assign busy = (state != ST_IDLE);

    // FC-11B: Blok Sekuensial ack_error
    always @(posedge clk_sys) begin
        if (rst) begin
            ack_error <= 1'b0;
        end else if (state == ST_START) begin
            ack_error <= 1'b0;
        end else if (((state == ST_ADDR_ACK) || (state == ST_WRITE_ACK)) &&
                     bit_done && sda_sample) begin
            ack_error <= 1'b1;
        end else begin
            ack_error <= ack_error;
        end
    end

    // FC-11C: Blok Sekuensial done
    always @(posedge clk_sys) begin
        if (rst) begin
            done <= 1'b0;
        end else if ((state == ST_STOP) && bit_done) begin
            done <= 1'b1;
        end else begin
            done <= 1'b0;
        end
    end

endmodule
