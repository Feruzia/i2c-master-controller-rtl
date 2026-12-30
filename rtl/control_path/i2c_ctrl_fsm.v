`timescale 1ns / 1ps

module i2c_ctrl_fsm (
    input  wire       clk_sys,       // Clock sistem 10 MHz
    input  wire       rst,           // Reset sinkron (active-high)
    input  wire       start_pulse,   // Strobe pemicu transaksi dari Modul 1
    input  wire       sda_sync_1,    // Status bus SDA tersinkronisasi dari Modul 2
    input  wire       rw_reg,        // Arah transaksi terkunci dari Modul 3 (0=Write, 1=Read)
    input  wire [1:0] q_step,        // Indeks kuartal fase bit (0..3) dari Modul 4
    input  wire       q2_start,      // Strobe awal Q2 dari Modul 4
    input  wire       bit_done,      // Strobe akhir 1 bit dari Modul 4
    input  wire       byte_done,     // Strobe akhir 1 byte dari Modul 8
    input  wire       sda_sample,    // Hasil pencuplikan SDA/ACK dari Modul 9

    // 4 output Moore murni (assign terpisah)
    output wire       timer_en,      // Enable pencacah waktu Modul 4
    output wire       cnt_en,        // Enable pencacah bit Modul 8
    output wire       frame_sel,     // Pemilih byte MUX Modul 6 (0=Addr+RW, 1=TX Data)
    output wire       rx_mode,       // Mode geser Modul 7 (0=TX, 1=RX)

    // 10 output kendali lainnya (combinational Output Decoder)
    output reg        latch_en,      // Kunci input (Modul 3) & set busy (Modul 11)
    output reg        load_en,       // Muat paralel frame_mux ke Modul 7
    output reg        shift_en,      // Geser kiri 1 bit di Modul 7
    output reg        cnt_load,      // Muat nilai awal 7 di Modul 8
    output reg        sample_en,     // Cuplik sda_sync_1 di Modul 9
    output reg        rx_capture_en, // Tangkap byte bacaan di Modul 10
    output reg        scl_drive_low, // Kendali driver SCL Modul 12
    output reg  [1:0] sda_mode,      // Mode driver SDA Modul 13
    output reg        done_set,      // Sinyal selesai transaksi ke Modul 11
    output reg        ack_err_set    // Sinyal NACK error ke Modul 11
);

    // 9 State FSM (4-bit Binary Encoding)
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE     = 4'd4;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_READ      = 4'd6;
    localparam [3:0] ST_READ_NACK = 4'd7;
    localparam [3:0] ST_STOP      = 4'd8;

    // Konstanta mode SDA (identik dengan Modul 13: sda_oe_gen)
    localparam [1:0] SDA_RELEASE   = 2'b00;
    localparam [1:0] SDA_DRIVE_LOW = 2'b01;
    localparam [1:0] SDA_SHIFT_MSB = 2'b10;

    // Kunci binary encoding 4-bit agar sintesis/PnR tidak mengubah jumlah FF / state ilegal
    (* fsm_encoding = "none" *) reg [3:0] state;
    reg [3:0] next_state;

    // 1. Register State (Sekuensial)
    always @(posedge clk_sys) begin
        if (rst) begin
            state <= ST_IDLE;
        end else begin
            state <= next_state;
        end
    end

    // 2. Next-State Decoder (Kombinasional)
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
                        next_state = ST_STOP;
                    end else if (!rw_reg) begin
                        next_state = ST_WRITE;
                    end else begin
                        next_state = ST_READ;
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

    // 3. 4 Output Moore Murni (terpisah dari always @(*) yang membaca next_state)
    assign timer_en  = (state >= ST_START) && (state <= ST_STOP);
    assign cnt_en    = (state == ST_ADDR) || (state == ST_WRITE) || (state == ST_READ);
    assign frame_sel = (state == ST_ADDR_ACK);
    assign rx_mode   = (state == ST_READ);

    // 4. Output Decoder (Event Transisi & Berbasis State)
    always @(*) begin
        // Default paling atas (anti-latch & aman pada state ilegal 4'd9..4'd15)
        latch_en      = 1'b0;
        load_en       = 1'b0;
        shift_en      = 1'b0;
        cnt_load      = 1'b0;
        sample_en     = 1'b0;
        rx_capture_en = 1'b0;
        scl_drive_low = 1'b0;
        sda_mode      = SDA_RELEASE;
        done_set      = 1'b0;
        ack_err_set   = 1'b0;

        // Output berbasis event transisi (state -> next_state)
        latch_en    = (state == ST_IDLE) && (next_state == ST_START);
        load_en     = ((state == ST_START) && (next_state == ST_ADDR)) ||
                      ((state == ST_ADDR_ACK) && (next_state == ST_WRITE));
        cnt_load    = ((state == ST_START) && (next_state == ST_ADDR)) ||
                      ((state == ST_ADDR_ACK) && (next_state == ST_WRITE)) ||
                      ((state == ST_ADDR_ACK) && (next_state == ST_READ));
        done_set    = (state == ST_STOP) && (next_state == ST_IDLE);
        ack_err_set = ((state == ST_ADDR_ACK) || (state == ST_WRITE_ACK)) &&
                      bit_done && sda_sample;

        // Output berbasis state aktif
        case (state)
            ST_IDLE: begin
                scl_drive_low = 1'b0;
                sda_mode      = SDA_RELEASE;
            end

            ST_START: begin
                scl_drive_low = (q_step == 2'd3);
                sda_mode      = (q_step != 2'd0) ? SDA_DRIVE_LOW : SDA_RELEASE;
            end

            ST_ADDR: begin
                shift_en      = bit_done && !byte_done;
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_SHIFT_MSB;
            end

            ST_ADDR_ACK: begin
                sample_en     = q2_start;
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_RELEASE;
            end

            ST_WRITE: begin
                shift_en      = bit_done && !byte_done;
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_SHIFT_MSB;
            end

            ST_WRITE_ACK: begin
                sample_en     = q2_start;
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_RELEASE;
            end

            ST_READ: begin
                shift_en      = bit_done && !byte_done;
                sample_en     = q2_start;
                rx_capture_en = byte_done;
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_RELEASE;
            end

            ST_READ_NACK: begin
                scl_drive_low = (q_step == 2'd0) || (q_step == 2'd3);
                sda_mode      = SDA_RELEASE;
            end

            ST_STOP: begin
                scl_drive_low = (q_step == 2'd0);
                sda_mode      = (q_step != 2'd3) ? SDA_DRIVE_LOW : SDA_RELEASE;
            end

            default: begin
                scl_drive_low = 1'b0;
                sda_mode      = SDA_RELEASE;
            end
        endcase
    end

endmodule
