`timescale 1ns / 1ps

module i2c_master_top (
    // Antarmuka Clock & Reset
    input  wire       clk_sys,   // Clock sistem 10 MHz (periode 100 ns)
    input  wire       rst,       // Reset sinkron (active-high)

    // Antarmuka Host
    input  wire       start,     // Pemicu transaksi dari host
    input  wire [6:0] addr,      // Alamat slave 7-bit
    input  wire       rw,        // Arah transaksi (0 = Write, 1 = Read)
    input  wire [7:0] tx_data,   // Data 8-bit yang akan dikirim ke slave
    output wire [7:0] rx_data,   // Data 8-bit hasil bacaan dari slave
    output wire       busy,      // Flag status sibuk (1 selama transaksi aktif)
    output wire       ack_error, // Flag sticky NACK error pada fase ACK
    output wire       done,      // Strobe 1 siklus clock saat transaksi selesai

    // Antarmuka Bus I2C (Core ASIC Sky130A, open-drain terpisah)
    input  wire       sda_in,    // Masukan jalur SDA
    output wire       scl_oe,    // Output enable open-drain SCL (1 = tarik LOW)
    output wire       sda_oe     // Output enable open-drain SDA (1 = tarik LOW)
);

    // Status & Timing Signals (Datapath -> Control Path, 8 sinyal / 9 bit)
    wire       start_pulse;
    wire       sda_sync_1;
    wire       rw_reg;
    wire [1:0] q_step;
    wire       q2_start;
    wire       bit_done;
    wire       byte_done;
    wire       sda_sample;

    // Control Signals (Control Path -> Datapath, 12 sinyal / 13 bit)
    wire       latch_en;
    wire       timer_en;
    wire       frame_sel;
    wire       load_en;
    wire       shift_en;
    wire       rx_mode;
    wire       cnt_load;
    wire       cnt_en;
    wire       sample_en;
    wire       rx_capture_en;
    wire       scl_drive_low;
    wire [1:0] sda_mode;

    // Level 1: Control Path (7 FF)
    i2c_control_path u_control_path (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .start_pulse   (start_pulse),
        .sda_sync_1    (sda_sync_1),
        .rw_reg        (rw_reg),
        .q_step        (q_step),
        .q2_start      (q2_start),
        .bit_done      (bit_done),
        .byte_done     (byte_done),
        .sda_sample    (sda_sample),
        .latch_en      (latch_en),
        .timer_en      (timer_en),
        .frame_sel     (frame_sel),
        .load_en       (load_en),
        .shift_en      (shift_en),
        .rx_mode       (rx_mode),
        .cnt_load      (cnt_load),
        .cnt_en        (cnt_en),
        .sample_en     (sample_en),
        .rx_capture_en (rx_capture_en),
        .scl_drive_low (scl_drive_low),
        .sda_mode      (sda_mode),
        .busy          (busy),
        .ack_error     (ack_error),
        .done          (done)
    );

    // Level 1: Datapath (48 FF)
    i2c_datapath u_datapath (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .start         (start),
        .addr          (addr),
        .rw            (rw),
        .tx_data       (tx_data),
        .sda_in        (sda_in),
        .latch_en      (latch_en),
        .timer_en      (timer_en),
        .frame_sel     (frame_sel),
        .load_en       (load_en),
        .shift_en      (shift_en),
        .rx_mode       (rx_mode),
        .cnt_load      (cnt_load),
        .cnt_en        (cnt_en),
        .sample_en     (sample_en),
        .rx_capture_en (rx_capture_en),
        .scl_drive_low (scl_drive_low),
        .sda_mode      (sda_mode),
        .start_pulse   (start_pulse),
        .sda_sync_1    (sda_sync_1),
        .rw_reg        (rw_reg),
        .q_step        (q_step),
        .q2_start      (q2_start),
        .bit_done      (bit_done),
        .byte_done     (byte_done),
        .sda_sample    (sda_sample),
        .rx_data       (rx_data),
        .scl_oe        (scl_oe),
        .sda_oe        (sda_oe)
    );

endmodule
