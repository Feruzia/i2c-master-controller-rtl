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

    // Antarmuka Bus I2C (Core ASIC Sky130A)
    input  wire       sda_in,    // Masukan jalur SDA dari pad ring
    output wire       scl_oe,    // Output enable open-drain SCL (1 = tarik LOW)
    output wire       sda_oe     // Output enable open-drain SDA (1 = tarik LOW)
);

    // =========================================================================
    // Sinyal Internal Antar-Modul (14 Net)
    // =========================================================================
    wire       start_pulse;
    wire       sda_sync_1;
    wire [6:0] addr_reg;
    wire       rw_reg;
    wire [7:0] tx_data_reg;
    wire [4:0] clk_cnt;
    wire [1:0] q_step;
    wire       bit_done;
    wire [3:0] state;
    wire [7:0] frame_mux;
    wire [7:0] shift_reg;
    wire [2:0] bit_cnt;
    wire       byte_done;
    wire       sda_sample;

    // =========================================================================
    // Blok 1: Pengondisian & Penguncian Masukan (M1 - M3)
    // =========================================================================
    trigger_edge_detector u_m01_edge_det (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .start       (start),
        .start_pulse (start_pulse)
    );

    input_sync_2ff u_m02_sda_sync (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sda_in     (sda_in),
        .sda_sync_1 (sda_sync_1)
    );

    tx_input_latch u_m03_tx_latch (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .state       (state),
        .q_step      (q_step),
        .clk_cnt     (clk_cnt),
        .addr        (addr),
        .rw          (rw),
        .tx_data     (tx_data),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg)
    );

    // =========================================================================
    // Blok 2: Pewaktu & Kendali Utama (M4, M5, M8)
    // =========================================================================
    baud_quarter_cnt u_m04_baud_cnt (
        .clk_sys  (clk_sys),
        .rst      (rst),
        .state    (state),
        .clk_cnt  (clk_cnt),
        .q_step   (q_step),
        .bit_done (bit_done)
    );

    i2c_ctrl_fsm u_m05_ctrl_fsm (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .start_pulse (start_pulse),
        .sda_sync_1  (sda_sync_1),
        .rw_reg      (rw_reg),
        .bit_done    (bit_done),
        .byte_done   (byte_done),
        .sda_sample  (sda_sample),
        .state       (state)
    );

    bit_byte_cnt u_m08_bit_cnt (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .state     (state),
        .bit_done  (bit_done),
        .bit_cnt   (bit_cnt),
        .byte_done (byte_done)
    );

    // =========================================================================
    // Blok 3: Jalur Data TX / RX (M6, M7, M9, M10)
    // =========================================================================
    tx_frame_mux u_m06_frame_mux (
        .state       (state),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg),
        .frame_mux   (frame_mux)
    );

    bidir_shift_reg u_m07_shift_reg (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .q_step     (q_step),
        .clk_cnt    (clk_cnt),
        .bit_cnt    (bit_cnt),
        .bit_done   (bit_done),
        .frame_mux  (frame_mux),
        .sda_sample (sda_sample),
        .shift_reg  (shift_reg)
    );

    sda_sampler u_m09_sda_samp (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .q_step     (q_step),
        .clk_cnt    (clk_cnt),
        .sda_sync_1 (sda_sync_1),
        .sda_sample (sda_sample)
    );

    rx_data_latch u_m10_rx_latch (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .byte_done  (byte_done),
        .shift_reg  (shift_reg),
        .sda_sample (sda_sample),
        .rx_data    (rx_data)
    );

    // =========================================================================
    // Blok 4: Status Host & Bus Open-Drain Driver (M11 - M13)
    // =========================================================================
    host_status_flags u_m11_status (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .bit_done   (bit_done),
        .sda_sample (sda_sample),
        .busy       (busy),
        .ack_error  (ack_error),
        .done       (done)
    );

    scl_oe_gen u_m12_scl_oe (
        .state  (state),
        .q_step (q_step),
        .scl_oe (scl_oe)
    );

    sda_oe_gen u_m13_sda_oe (
        .state     (state),
        .q_step    (q_step),
        .shift_reg (shift_reg),
        .sda_oe    (sda_oe)
    );

endmodule
