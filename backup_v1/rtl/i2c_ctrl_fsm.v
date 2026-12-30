`timescale 1ns / 1ps

module i2c_ctrl_fsm (
    input  wire       clk_sys,     // Clock sistem 10 MHz
    input  wire       rst,         // Reset sinkron (active-high)
    input  wire       start_pulse, // Pulsa pemicu transaksi dari Modul 1
    input  wire       sda_sync_1,  // Status bus SDA tersinkronisasi dari Modul 2
    input  wire       rw_reg,      // Arah transaksi terkunci dari Modul 3 (0=Write, 1=Read)
    input  wire       bit_done,    // Penanda akhir 1 periode bit dari Modul 4
    input  wire       byte_done,   // Penanda akhir 8 bit data/alamat
    input  wire       sda_sample,  // Hasil pembacaan bit SDA/ACK
    output reg  [3:0] state        // State aktif FSM (4-bit Binary Encoding)
);

    // Definisi 9 State Binary Encoding (4-bit)
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE     = 4'd4;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_READ      = 4'd6;
    localparam [3:0] ST_READ_NACK = 4'd7;
    localparam [3:0] ST_STOP      = 4'd8;

    reg [3:0] next_state;

    // Blok Sekuensial: Register State
    always @(posedge clk_sys) begin
        if (rst) begin
            state <= ST_IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Blok Kombinasional: Logika Transisi Next-State
    always @(*) begin
        next_state = state;
        case (state)
            ST_IDLE: begin
                if (start_pulse && sda_sync_1) begin
                    next_state = ST_START;
                end
            end

            ST_START: begin
                if (bit_done) begin
                    next_state = ST_ADDR;
                end
            end

            ST_ADDR: begin
                if (byte_done) begin
                    next_state = ST_ADDR_ACK;
                end
            end

            ST_ADDR_ACK: begin
                if (bit_done) begin
                    if (sda_sample) begin
                        next_state = ST_STOP;      // NACK diterima -> hentikan transaksi
                    end else if (!rw_reg) begin
                        next_state = ST_WRITE;     // ACK diterima & rw=0 -> mode Write
                    end else begin
                        next_state = ST_READ;      // ACK diterima & rw=1 -> mode Read
                    end
                end
            end

            ST_WRITE: begin
                if (byte_done) begin
                    next_state = ST_WRITE_ACK;
                end
            end

            ST_WRITE_ACK: begin
                if (bit_done) begin
                    next_state = ST_STOP;
                end
            end

            ST_READ: begin
                if (byte_done) begin
                    next_state = ST_READ_NACK;
                end
            end

            ST_READ_NACK: begin
                if (bit_done) begin
                    next_state = ST_STOP;
                end
            end

            ST_STOP: begin
                if (bit_done) begin
                    next_state = ST_IDLE;
                end
            end

            default: begin
                next_state = ST_IDLE;
            end
        endcase
    end

endmodule
