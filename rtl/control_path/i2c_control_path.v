`timescale 1ns / 1ps

module i2c_control_path (
    // Clock & Reset
    input  wire       clk_sys,
    input  wire       rst,

    // Status & Timing Signals dari Datapath (8 sinyal / 9 bit)
    input  wire       start_pulse,
    input  wire       sda_sync_1,
    input  wire       rw_reg,
    input  wire [1:0] q_step,
    input  wire       q2_start,
    input  wire       bit_done,
    input  wire       byte_done,
    input  wire       sda_sample,

    // Control Signals ke Datapath (12 sinyal / 13 bit)
    output wire       latch_en,
    output wire       timer_en,
    output wire       frame_sel,
    output wire       load_en,
    output wire       shift_en,
    output wire       rx_mode,
    output wire       cnt_load,
    output wire       cnt_en,
    output wire       sample_en,
    output wire       rx_capture_en,
    output wire       scl_drive_low,
    output wire [1:0] sda_mode,

    // Status Flags ke Host (3 sinyal / 3 bit)
    output wire       busy,
    output wire       ack_error,
    output wire       done
);

    // Net internal antar sub-modul Control Path (3 sinyal / 3 bit)
    wire latch_en_int;
    wire done_set;
    wire ack_err_set;

    assign latch_en = latch_en_int;

    // Modul 5: Main Protocol FSM (9-state, 4 FF)
    i2c_ctrl_fsm u_m05_ctrl_fsm (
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
        .timer_en      (timer_en),
        .cnt_en        (cnt_en),
        .frame_sel     (frame_sel),
        .rx_mode       (rx_mode),
        .latch_en      (latch_en_int),
        .load_en       (load_en),
        .shift_en      (shift_en),
        .cnt_load      (cnt_load),
        .sample_en     (sample_en),
        .rx_capture_en (rx_capture_en),
        .scl_drive_low (scl_drive_low),
        .sda_mode      (sda_mode),
        .done_set      (done_set),
        .ack_err_set   (ack_err_set)
    );

    // Modul 11: Host Status Flags (3 FF)
    host_status_flags u_m11_status (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .latch_en    (latch_en_int),
        .done_set    (done_set),
        .ack_err_set (ack_err_set),
        .busy        (busy),
        .done        (done),
        .ack_error   (ack_error)
    );

endmodule
