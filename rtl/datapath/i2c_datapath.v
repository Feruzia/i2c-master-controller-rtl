`timescale 1ns / 1ps

module i2c_datapath (
    // Clock & Reset
    input  wire       clk_sys,
    input  wire       rst,

    // Masukan dari Host & Bus Eksternal (5 sinyal / 18 bit)
    input  wire       start,
    input  wire [6:0] addr,
    input  wire       rw,
    input  wire [7:0] tx_data,
    input  wire       sda_in,

    // Control Signals dari Control Path (12 sinyal / 13 bit)
    input  wire       latch_en,
    input  wire       timer_en,
    input  wire       frame_sel,
    input  wire       load_en,
    input  wire       shift_en,
    input  wire       rx_mode,
    input  wire       cnt_load,
    input  wire       cnt_en,
    input  wire       sample_en,
    input  wire       rx_capture_en,
    input  wire       scl_drive_low,
    input  wire [1:0] sda_mode,

    // Status & Timing Signals ke Control Path (8 sinyal / 9 bit)
    output wire       start_pulse,
    output wire       sda_sync_1,
    output wire       rw_reg,
    output wire [1:0] q_step,
    output wire       q2_start,
    output wire       bit_done,
    output wire       byte_done,
    output wire       sda_sample,

    // Keluaran ke Host & Bus Eksternal (3 sinyal / 10 bit)
    output wire [7:0] rx_data,
    output wire       scl_oe,
    output wire       sda_oe
);

    // 4 net internal murni (31 bit)
    wire [6:0] addr_reg;
    wire [7:0] tx_data_reg;
    wire [7:0] frame_mux;
    wire [7:0] shift_reg;

    // 4 net cabang fan-out (internal Datapath + output ke Control Path)
    wire sda_sync_1_int;
    wire rw_reg_int;
    wire bit_done_int;
    wire sda_sample_int;

    assign sda_sync_1 = sda_sync_1_int;
    assign rw_reg     = rw_reg_int;
    assign bit_done   = bit_done_int;
    assign sda_sample = sda_sample_int;

    // Modul 1: Edge Detector (1 FF)
    trigger_edge_detector u_m01_edge_det (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .start       (start),
        .start_pulse (start_pulse)
    );

    // Modul 2: 2-FF Synchronizer (2 FF)
    input_sync_2ff u_m02_sda_sync (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sda_in     (sda_in),
        .sda_sync_1 (sda_sync_1_int)
    );

    // Modul 3: Input Latch Register (16 FF)
    tx_input_latch u_m03_tx_latch (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .latch_en    (latch_en),
        .addr        (addr),
        .rw          (rw),
        .tx_data     (tx_data),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg_int),
        .tx_data_reg (tx_data_reg)
    );

    // Modul 4: Quarter-Phase Counter (7 FF)
    baud_quarter_cnt u_m04_baud_cnt (
        .clk_sys  (clk_sys),
        .rst      (rst),
        .timer_en (timer_en),
        .q_step   (q_step),
        .q2_start (q2_start),
        .bit_done (bit_done_int)
    );

    // Modul 6: Byte-Frame MUX (0 FF, kombinasional)
    tx_frame_mux u_m06_frame_mux (
        .frame_sel   (frame_sel),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg_int),
        .tx_data_reg (tx_data_reg),
        .frame_mux   (frame_mux)
    );

    // Modul 7: 8-Bit Shift Register (8 FF)
    bidir_shift_reg u_m07_shift_reg (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .load_en    (load_en),
        .shift_en   (shift_en),
        .rx_mode    (rx_mode),
        .frame_mux  (frame_mux),
        .sda_sample (sda_sample_int),
        .shift_reg  (shift_reg)
    );

    // Modul 8: Byte Bit Counter (3 FF)
    bit_byte_cnt u_m08_bit_cnt (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .cnt_load  (cnt_load),
        .cnt_en    (cnt_en),
        .bit_done  (bit_done_int),
        .byte_done (byte_done)
    );

    // Modul 9: Bus Input Sampler (1 FF)
    sda_sampler u_m09_sda_samp (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sample_en  (sample_en),
        .sda_sync_1 (sda_sync_1_int),
        .sda_sample (sda_sample_int)
    );

    // Modul 10: RX Output Register (8 FF)
    rx_data_latch u_m10_rx_latch (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .rx_capture_en (rx_capture_en),
        .shift_reg_low (shift_reg[6:0]),
        .sda_sample    (sda_sample_int),
        .rx_data       (rx_data)
    );

    // Modul 12: SCL Open-Drain Driver (1 FF)
    scl_oe_gen u_m12_scl_oe (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .scl_drive_low (scl_drive_low),
        .scl_oe        (scl_oe)
    );

    // Modul 13: SDA Open-Drain Driver (1 FF)
    sda_oe_gen u_m13_sda_oe (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .sda_mode  (sda_mode),
        .shift_msb (shift_reg[7]),
        .sda_oe    (sda_oe)
    );

endmodule
