`timescale 1ns / 1ps

// =============================================================================
// Testbench Top-Level Lengkap Sesuai:
//   Modul i2c/docs/Testplan Simulasi Top-Level I2C Master v2.docx
//
// Cakupan: 31 Skenario (Jalur A: Perilaku DUT, Jalur B: Validasi Monitor,
//          Jalur C: Ketahanan Internal State Ilegal FSM)
//   - A. Data & Kondisi Benar : P-01 s.d. P-06
//   - B. Data & Kondisi Salah : N-01 s.d. N-11 (N-09..N-11 Jalur B)
//   - C. Extreme Cases        : E-01, E-02a, E-02b, E-03, E-04a, E-04b, E-05,
//                               E-06a, E-06b, E-06c, E-07, E-08, E-09, E-10
//
// Catatan: File terpisah dari tb_i2c_master_top.v (file lama tetap utuh).
//          Kompatibel Verilog-2001 (Vivado XSIM).
// =============================================================================

module tb_i2c_master_top_testplan;

    // =========================================================================
    // HANYA 15 SINYAL RESMI DI LEVEL TOP AGAR WAVEFORM BERSIH
    // (13 port resmi Level 0 + jalur bus scl dan sda)
    // =========================================================================
    reg        clk_sys;
    reg        rst;
    reg        start;
    reg  [6:0] addr;
    reg        rw;
    reg  [7:0] tx_data;
    wire [7:0] rx_data;
    wire       busy;
    wire       ack_error;
    wire       done;
    wire       scl_oe;
    wire       sda_oe;
    wire       sda_in;
    tri1       scl;
    tri1       sda;

    // Driver open-drain Master
    assign scl = scl_oe ? 1'b0 : 1'bz;
    assign sda = sda_oe ? 1'b0 : 1'bz;

    // Instansiasi DUT Top-Level
    i2c_master_top u_dut (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .start     (start),
        .addr      (addr),
        .rw        (rw),
        .tx_data   (tx_data),
        .sda_in    (sda_in),
        .rx_data   (rx_data),
        .busy      (busy),
        .ack_error (ack_error),
        .done      (done),
        .scl_oe    (scl_oe),
        .sda_oe    (sda_oe)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // =========================================================================
    // LINGKUNGAN BANTU (TERSEMBUNYI DI SUB-SCOPE tb_env)
    // =========================================================================
    generate
        if (1) begin : tb_env
            // Konstanta State FSM (identik dengan i2c_ctrl_fsm.v)
            localparam [3:0] ST_IDLE      = 4'd0;
            localparam [3:0] ST_START     = 4'd1;
            localparam [3:0] ST_ADDR      = 4'd2;
            localparam [3:0] ST_ADDR_ACK  = 4'd3;
            localparam [3:0] ST_WRITE     = 4'd4;
            localparam [3:0] ST_WRITE_ACK = 4'd5;
            localparam [3:0] ST_READ      = 4'd6;
            localparam [3:0] ST_READ_NACK = 4'd7;
            localparam [3:0] ST_STOP      = 4'd8;

            // Kontrol stimulus bersama
            reg  [7:0] slv_read_data;
            reg        slv_force_data_nack;
            reg        tb_sda_oe;
            reg        tb_scl_stuck_high;
            reg        tb_scl_force_low;
            reg        tb_cut_slv50_oe;
            reg        sda_in_ovrd_en;
            reg        sda_in_ovrd_val;

            // Kontrol & sinyal fault-injection monitor (granular protokol / 4-state X / watchdog)
            reg        mon_proto_en;
            reg        mon_x_en;
            reg        mon_wd_en;
            reg        mon_fault_mode;
            reg        mon_quiet;
            reg        fault_scl;
            reg        fault_sda;
            reg        fault_sda_oe;
            reg        fault_rst;

            wire       mon_scl;
            wire       mon_sda;
            wire       mon_sda_oe;
            wire       mon_rst;

            assign mon_scl    = mon_fault_mode ? fault_scl    : scl;
            assign mon_sda    = mon_fault_mode ? fault_sda    : sda;
            assign mon_sda_oe = mon_fault_mode ? fault_sda_oe : sda_oe;
            assign mon_rst    = mon_fault_mode ? fault_rst    : rst;

            // Kontrol SCL menuju model Target (khusus E-03a stuck HIGH)
            wire slv_scl;
            assign slv_scl = tb_scl_stuck_high ? 1'b1 : scl;

            // Paksa SCL LOW eksternal (khusus E-03b stuck LOW saat STOP)
            assign scl = tb_scl_force_low ? 1'b0 : 1'bz;

            // Output 5 model Target (alamat kosong: 7'h55 dan 7'h18)
            wire       slave50_sda_oe;
            wire       slv50_oe_bus;
            wire [6:0] slv50_rx_addr;
            wire [7:0] slv50_last_write_data;
            wire       slv50_write_valid;
            wire       slv50_rx_master_nack;

            wire       slave68_sda_oe;
            wire [6:0] slv68_rx_addr;
            wire [7:0] slv68_last_write_data;
            wire       slv68_write_valid;
            wire       slv68_rx_master_nack;

            wire       slave2a_sda_oe;
            wire [6:0] slv2a_rx_addr;
            wire [7:0] slv2a_last_write_data;
            wire       slv2a_write_valid;
            wire       slv2a_rx_master_nack;

            wire       slave00_sda_oe;
            wire [6:0] slv00_rx_addr;
            wire [7:0] slv00_last_write_data;
            wire       slv00_write_valid;
            wire       slv00_rx_master_nack;

            wire       slave7f_sda_oe;
            wire [6:0] slv7f_rx_addr;
            wire [7:0] slv7f_last_write_data;
            wire       slv7f_write_valid;
            wire       slv7f_rx_master_nack;

            // Gate pemotong khusus E-02b (Target 7'h50 hanya kirim 5 bit)
            assign slv50_oe_bus = slave50_sda_oe & ~tb_cut_slv50_oe;

            // Driver open-drain terpisah (tidak di-OR agar 1'bx tidak tertutup)
            assign sda = slv50_oe_bus   ? 1'b0 : 1'bz;
            assign sda = slave68_sda_oe ? 1'b0 : 1'bz;
            assign sda = slave2a_sda_oe ? 1'b0 : 1'bz;
            assign sda = slave00_sda_oe ? 1'b0 : 1'bz;
            assign sda = slave7f_sda_oe ? 1'b0 : 1'bz;
            assign sda = tb_sda_oe      ? 1'b0 : 1'bz;

            // Instansiasi 5 model Target
            i2c_slave_model #(.SLAVE_ADDR(7'h50)) u_slave_50 (
                .scl             (slv_scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave50_sda_oe),
                .rx_addr         (slv50_rx_addr),
                .last_write_data (slv50_last_write_data),
                .write_valid     (slv50_write_valid),
                .rx_master_nack  (slv50_rx_master_nack)
            );

            i2c_slave_model #(.SLAVE_ADDR(7'h68)) u_slave_68 (
                .scl             (slv_scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave68_sda_oe),
                .rx_addr         (slv68_rx_addr),
                .last_write_data (slv68_last_write_data),
                .write_valid     (slv68_write_valid),
                .rx_master_nack  (slv68_rx_master_nack)
            );

            i2c_slave_model #(.SLAVE_ADDR(7'h2A)) u_slave_2a (
                .scl             (slv_scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave2a_sda_oe),
                .rx_addr         (slv2a_rx_addr),
                .last_write_data (slv2a_last_write_data),
                .write_valid     (slv2a_write_valid),
                .rx_master_nack  (slv2a_rx_master_nack)
            );

            i2c_slave_model #(.SLAVE_ADDR(7'h00)) u_slave_00 (
                .scl             (slv_scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave00_sda_oe),
                .rx_addr         (slv00_rx_addr),
                .last_write_data (slv00_last_write_data),
                .write_valid     (slv00_write_valid),
                .rx_master_nack  (slv00_rx_master_nack)
            );

            i2c_slave_model #(.SLAVE_ADDR(7'h7F)) u_slave_7f (
                .scl             (slv_scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave7f_sda_oe),
                .rx_addr         (slv7f_rx_addr),
                .last_write_data (slv7f_last_write_data),
                .write_valid     (slv7f_write_valid),
                .rx_master_nack  (slv7f_rx_master_nack)
            );

            // =================================================================
            // COUNTER ERROR & STATE MONITOR PROTOKOL / TIMING / 4-STATE / WD
            // =================================================================
            integer  err_a;
            integer  err_b;
            integer  err_c;
            integer  mon_err_cnt;
            integer  mon_err_a;
            integer  probe_err_cnt;
            integer  wd_cnt;
            integer  start_cnt_txn;
            integer  stop_cnt_txn;
            integer  scl_fall_cnt;
            reg      in_txn;
            reg      master_sda_chg_valid;
            reg      wait_hd_dat;
            realtime t_scl_rise;
            realtime t_scl_fall;
            realtime t_sda_start;
            realtime t_sda_stop;
            realtime t_master_sda_chg;

            // Variabel probe read-only khusus P-04
            reg      probe_p04_en;
            reg      probe_have_prev;
            reg      exp_scl_oe_d;
            reg      cap_sda_in_48;
            reg      check_samp_next;

            // Variabel cek jarak sda_oe STOP -> START khusus P-05 (51 siklus = 5100 ns)
            reg      p05_chk_b2b_en;
            reg      b2b_wait_start;
            realtime t_b2b_stop_sda;
            integer  b2b_gap_ok_cnt;

            task reset_monitor_state;
                begin
                    in_txn               = 1'b0;
                    start_cnt_txn        = 0;
                    stop_cnt_txn         = 0;
                    scl_fall_cnt         = 0;
                    master_sda_chg_valid = 1'b0;
                    wait_hd_dat          = 1'b0;
                    t_scl_rise           = 0.0;
                    t_scl_fall           = 0.0;
                    t_sda_start          = 0.0;
                    t_sda_stop           = 0.0;
                    t_master_sda_chg     = 0.0;
                    wd_cnt               = 0;
                end
            endtask

            // Watchdog & cek 4-state X pada Jalur A (saat !mon_fault_mode)
            always @(posedge clk_sys) begin
                if (mon_rst) begin
                    reset_monitor_state;
                end else if (!mon_fault_mode) begin
                    if (mon_wd_en) begin
                        if (!busy || done) begin
                            wd_cnt = 0;
                        end else begin
                            wd_cnt = wd_cnt + 1;
                            if (wd_cnt > 2100) begin
                                if (!mon_quiet)
                                    $display("[FAIL][MON] Watchdog timeout (>2100 siklus tanpa done) @ t=%0t", $time);
                                mon_err_cnt = mon_err_cnt + 1;
                                wd_cnt = 0;
                            end
                        end
                    end else begin
                        wd_cnt = 0;
                    end

                    if (mon_x_en) begin
                        if ((scl === 1'bx) || (sda === 1'bx)) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] Terdeteksi X pada bus (scl=%b sda=%b) @ t=%0t", scl, sda, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        if ((busy === 1'bx) || (done === 1'bx) || (ack_error === 1'bx) ||
                            (scl_oe === 1'bx) || (sda_oe === 1'bx)) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] Terdeteksi X pada output DUT @ t=%0t", $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                end
            end

            // Deteksi START, cek t_BUF (STOP->START >= 4700 ns), & perubahan ilegal SDA turun saat SCL == 1
            always @(negedge mon_sda) begin
                if (mon_proto_en && !mon_rst && (mon_scl === 1'b1)) begin
                    if (in_txn) begin
                        if (!mon_quiet)
                            $display("[FAIL][MON] Deteksi >1 START tanpa STOP @ t=%0t", $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end else if ((t_sda_stop > 0.0) && (($realtime - t_sda_stop) < 4700.0)) begin
                        if (!mon_quiet)
                            $display("[FAIL][MON] t_BUF (jeda STOP->START) = %0.1f ns (< 4700.0 ns) @ t=%0t",
                                     $realtime - t_sda_stop, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    in_txn        = 1'b1;
                    start_cnt_txn = start_cnt_txn + 1;
                    scl_fall_cnt  = 0;
                    t_sda_start   = $realtime;
                end
            end

            // Deteksi STOP, cek urutan S/P, jumlah pulsa bit, & t_SU;STO (jeda SCL->SDA)
            always @(posedge mon_sda) begin
                if (mon_proto_en && !mon_rst && (mon_scl === 1'b1)) begin
                    stop_cnt_txn = stop_cnt_txn + 1;
                    if (!in_txn || (start_cnt_txn != 1) || (stop_cnt_txn != 1)) begin
                        if (!mon_quiet)
                            $display("[FAIL][MON] Urutan START/STOP tidak valid (S=%0d P=%0d) @ t=%0t",
                                     start_cnt_txn, stop_cnt_txn, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    // 1 fall START + 9 bit (Addr NACK = 10) atau 18 bit (1 byte penuh = 19)
                    if ((scl_fall_cnt != 10) && (scl_fall_cnt != 19)) begin
                        if (!mon_quiet)
                            $display("[FAIL][MON] Jumlah tepi turun SCL sebelum STOP = %0d (harap 10 atau 19) @ t=%0t",
                                     scl_fall_cnt, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    if ((t_scl_rise > 0.0) && (($realtime - t_scl_rise) != 5000.0)) begin
                        if (!mon_quiet)
                            $display("[FAIL][MON] t_SU;STO (jeda SCL->SDA) = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                     $realtime - t_scl_rise, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    t_sda_stop           = $realtime;
                    in_txn               = 1'b0;
                    start_cnt_txn        = 0;
                    stop_cnt_txn         = 0;
                    scl_fall_cnt         = 0;
                    master_sda_chg_valid = 1'b0;
                    wait_hd_dat          = 1'b0;
                end
            end

            // Monitor t_LOW & t_SU;DAT (jeda Q0)
            always @(posedge mon_scl) begin
                if (mon_proto_en && !mon_rst && in_txn) begin
                    t_scl_rise = $realtime;
                    if (scl_fall_cnt > 0) begin
                        if (($realtime - t_scl_fall) != 5000.0) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] t_LOW = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                         $realtime - t_scl_fall, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                    if (master_sda_chg_valid) begin
                        if (($realtime - t_master_sda_chg) < 2500.0) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] t_SU;DAT (jeda Q0) = %0.1f ns (< 2500.0 ns) @ t=%0t",
                                         $realtime - t_master_sda_chg, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        master_sda_chg_valid = 1'b0;
                    end
                end
            end

            // Monitor t_HD;STA (jeda SDA->SCL) & t_HIGH
            always @(negedge mon_scl) begin
                if (mon_proto_en && !mon_rst && in_txn) begin
                    t_scl_fall   = $realtime;
                    scl_fall_cnt = scl_fall_cnt + 1;
                    if (scl_fall_cnt == 1) begin
                        if (($realtime - t_sda_start) != 5000.0) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] t_HD;STA (jeda SDA->SCL) = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                         $realtime - t_sda_start, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end else begin
                        if (($realtime - t_scl_rise) != 5000.0) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] t_HIGH = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                         $realtime - t_scl_rise, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                    wait_hd_dat = 1'b1;
                end
            end

            // Monitor t_HD;DAT (jeda Q3) pada transisi sda_oe Master saat SCL == 0
            always @(mon_sda_oe) begin
                if (mon_proto_en && !mon_rst && in_txn && (mon_scl === 1'b0)) begin
                    t_master_sda_chg     = $realtime;
                    master_sda_chg_valid = 1'b1;
                    if (wait_hd_dat) begin
                        if (($realtime - t_scl_fall) < 2500.0) begin
                            if (!mon_quiet)
                                $display("[FAIL][MON] t_HD;DAT (jeda Q3) = %0.1f ns (< 2500.0 ns) @ t=%0t",
                                         $realtime - t_scl_fall, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        wait_hd_dat = 1'b0;
                    end
                end
            end

            // Probe read-only khusus P-04 (geser siklus 99, cuplik 48->50, offset +1 scl_oe)
            always @(posedge clk_sys) begin
                if (!rst && probe_p04_en) begin
                    if (u_dut.u_control_path.u_m05_ctrl_fsm.shift_en) begin
                        if ((u_dut.u_datapath.u_m04_baud_cnt.q_step !== 2'd3) ||
                            (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt !== 5'd24)) begin
                            $display("[FAIL][P-04] shift_en aktif di luar siklus 99 (q=%0d cnt=%0d) @ t=%0t",
                                     u_dut.u_datapath.u_m04_baud_cnt.q_step,
                                     u_dut.u_datapath.u_m04_baud_cnt.clk_cnt, $time);
                            probe_err_cnt = probe_err_cnt + 1;
                        end
                    end
                    if (u_dut.u_control_path.u_m05_ctrl_fsm.sample_en) begin
                        if ((u_dut.u_datapath.u_m04_baud_cnt.q_step !== 2'd2) ||
                            (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt !== 5'd0)) begin
                            $display("[FAIL][P-04] sample_en aktif di luar siklus 50 (q=%0d cnt=%0d) @ t=%0t",
                                     u_dut.u_datapath.u_m04_baud_cnt.q_step,
                                     u_dut.u_datapath.u_m04_baud_cnt.clk_cnt, $time);
                            probe_err_cnt = probe_err_cnt + 1;
                        end
                    end
                    exp_scl_oe_d <= u_dut.u_control_path.u_m05_ctrl_fsm.scl_drive_low;
                    if (probe_have_prev) begin
                        if (scl_oe !== exp_scl_oe_d) begin
                            $display("[FAIL][P-04] scl_oe tidak bergeser +1 siklus dari scl_drive_low @ t=%0t", $time);
                            probe_err_cnt = probe_err_cnt + 1;
                        end
                    end
                    probe_have_prev <= 1'b1;

                    if ((u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1) &&
                        (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd23)) begin
                        cap_sda_in_48 <= sda_in;
                    end
                    if (check_samp_next) begin
                        if (u_dut.u_datapath.u_m09_sda_samp.sda_sample !== cap_sda_in_48) begin
                            $display("[FAIL][P-04] sda_sample (%b) != sda_in siklus 48 (%b) @ t=%0t",
                                     u_dut.u_datapath.u_m09_sda_samp.sda_sample, cap_sda_in_48, $time);
                            probe_err_cnt = probe_err_cnt + 1;
                        end
                        check_samp_next <= 1'b0;
                    end
                    if (u_dut.u_control_path.u_m05_ctrl_fsm.sample_en) begin
                        check_samp_next <= 1'b1;
                    end
                end else begin
                    probe_have_prev <= 1'b0;
                    check_samp_next <= 1'b0;
                end
            end

            // Pengukur jarak sda_oe STOP -> START khusus P-05 (harus tepat 51 siklus / 5100.0 ns)
            always @(negedge sda_oe) begin
                if (p05_chk_b2b_en && (u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_STOP)) begin
                    t_b2b_stop_sda = $realtime;
                    b2b_wait_start = 1'b1;
                end
            end

            always @(posedge sda_oe) begin
                if (p05_chk_b2b_en && b2b_wait_start) begin
                    if (($realtime - t_b2b_stop_sda) == 5100.0) begin
                        b2b_gap_ok_cnt = b2b_gap_ok_cnt + 1;
                    end else begin
                        $display("[FAIL] P-05 jarak sda_oe STOP->START = %0.1f ns (harap 5100.0 ns / 51 siklus) @ t=%0t",
                                 $realtime - t_b2b_stop_sda, $time);
                        err_a = err_a + 1;
                    end
                    b2b_wait_start = 1'b0;
                end
            end

            // =================================================================
            // TASK BANTU
            // =================================================================
            task do_sync_reset;
                input integer rst_cycles;
                begin
                    @(negedge clk_sys);
                    tb_sda_oe         = 1'b0;
                    tb_scl_stuck_high = 1'b0;
                    tb_scl_force_low  = 1'b0;
                    tb_cut_slv50_oe   = 1'b0;
                    sda_in_ovrd_en    = 1'b0;
                    sda_in_ovrd_val   = 1'b1;
                    start             = 1'b0;
                    addr              = 7'h00;
                    rw                = 1'b0;
                    tx_data           = 8'h00;
                    rst               = 1'b1;
                    repeat (rst_cycles) @(posedge clk_sys);
                    #1;
                    reset_monitor_state;
                    @(negedge clk_sys);
                    rst = 1'b0;
                    repeat (3) @(posedge clk_sys);
                end
            endtask

            task run_txn;
                input  [6:0]   t_addr;
                input          t_rw;
                input  [7:0]   t_wdata;
                input          t_nack_data;
                input  [7:0]   t_rdata;
                input  integer exp_busy_cyc;
                input          already_at_done;
                output integer out_busy_cyc;
                output integer out_done_cyc;
                integer cyc;
                begin
                    slv_force_data_nack = t_nack_data;
                    slv_read_data       = t_rdata;
                    if (!already_at_done) begin
                        @(negedge clk_sys);
                    end
                    addr    = t_addr;
                    rw      = t_rw;
                    tx_data = t_wdata;
                    start   = 1'b1;
                    @(posedge clk_sys); #1; // siklus 1: masuk ST_START, busy=1
                    out_busy_cyc = 0;
                    cyc          = 1;
                    @(negedge clk_sys);
                    start = 1'b0;
                    while ((done !== 1'b1) && (cyc <= 2150)) begin
                        if (busy === 1'b1) begin
                            out_busy_cyc = out_busy_cyc + 1;
                        end
                        @(posedge clk_sys); #1;
                        cyc = cyc + 1;
                    end
                    out_done_cyc = cyc;
                    if ((out_busy_cyc != exp_busy_cyc) || (out_done_cyc != (exp_busy_cyc + 1))) begin
                        $display("[FAIL] Durasi transaksi addr=%02h rw=%b: busy=%0d (harap %0d), done@%0d (harap %0d)",
                                 t_addr, t_rw, out_busy_cyc, exp_busy_cyc, out_done_cyc, exp_busy_cyc + 1);
                        err_a = err_a + 1;
                    end
                end
            endtask

            task check_all_reset_clean;
                input [8*24-1:0] label;
                begin
                    if ((busy !== 1'b0) || (done !== 1'b0) || (ack_error !== 1'b0) ||
                        (scl_oe !== 1'b0) || (sda_oe !== 1'b0) || (rx_data !== 8'h00) ||
                        (u_dut.u_datapath.u_m09_sda_samp.sda_sample !== 1'b1) ||
                        (u_dut.u_datapath.u_m02_sda_sync.sda_sync_1 !== 1'b1) ||
                        (slave50_sda_oe !== 1'b0) || (slave68_sda_oe !== 1'b0) ||
                        (slave2a_sda_oe !== 1'b0) || (slave00_sda_oe !== 1'b0) ||
                        (slave7f_sda_oe !== 1'b0)) begin
                        $display("[FAIL] %0s: state pasca-reset tidak bersih (b=%b d=%b e=%b scl=%b sda=%b rx=%h samp=%b sync=%b)",
                                 label, busy, done, ack_error, scl_oe, sda_oe, rx_data,
                                 u_dut.u_datapath.u_m09_sda_samp.sda_sample,
                                 u_dut.u_datapath.u_m02_sda_sync.sda_sync_1);
                        err_a = err_a + 1;
                    end
                end
            endtask

            // =================================================================
            // SEKUENS UTAMA: 31 SKENARIO TESTPLAN V2
            // =================================================================
            initial begin : main_seq
                integer i;
                integer bcyc;
                integer dcyc;
                integer prev_err;
                integer prev_mon;
                integer ph;
                integer ill_st;
                integer q_sel;
                reg [7:0] wr_pats   [0:5];
                reg [7:0] rd_pats   [0:5];
                reg [6:0] tgt_addrs [0:2];
                reg [6:0] cur_addr;
                reg [7:0] cur_data;
                reg       cur_rw;
                reg       cur_nack;
                reg       prev_slv_ok;

                wr_pats[0] = 8'hA5; wr_pats[1] = 8'h5A; wr_pats[2] = 8'h00;
                wr_pats[3] = 8'hFF; wr_pats[4] = 8'h01; wr_pats[5] = 8'h80;
                rd_pats[0] = 8'hC3; rd_pats[1] = 8'h00; rd_pats[2] = 8'hFF;
                rd_pats[3] = 8'h3C; rd_pats[4] = 8'h01; rd_pats[5] = 8'h80;
                tgt_addrs[0] = 7'h50; tgt_addrs[1] = 7'h68; tgt_addrs[2] = 7'h2A;

                // Inisialisasi global
                err_a               = 0;
                err_b               = 0;
                err_c               = 0;
                mon_err_cnt         = 0;
                mon_err_a           = 0;
                probe_err_cnt       = 0;
                probe_p04_en        = 1'b0;
                probe_have_prev     = 1'b0;
                exp_scl_oe_d        = 1'b0;
                cap_sda_in_48       = 1'b1;
                check_samp_next     = 1'b0;
                p05_chk_b2b_en      = 1'b0;
                b2b_wait_start      = 1'b0;
                t_b2b_stop_sda      = 0.0;
                b2b_gap_ok_cnt      = 0;
                slv_read_data       = 8'h00;
                slv_force_data_nack = 1'b0;
                tb_sda_oe           = 1'b0;
                tb_scl_stuck_high   = 1'b0;
                tb_scl_force_low    = 1'b0;
                tb_cut_slv50_oe     = 1'b0;
                sda_in_ovrd_en      = 1'b0;
                sda_in_ovrd_val     = 1'b1;
                mon_proto_en        = 1'b0;
                mon_x_en            = 1'b0;
                mon_wd_en           = 1'b0;
                mon_fault_mode      = 1'b0;
                mon_quiet           = 1'b0;
                fault_scl           = 1'b1;
                fault_sda           = 1'b1;
                fault_sda_oe        = 1'b0;
                fault_rst           = 1'b0;
                reset_monitor_state;

                $display("==========================================================");
                $display("MULAI: tb_i2c_master_top_testplan (31 skenario, A/B/C)");
                $display("==========================================================");

                // =============================================================
                // A. SKENARIO DATA & KONDISI BENAR (JALUR A)
                // =============================================================
                $display("--- BAGIAN A: DATA & KONDISI BENAR (JALUR A) ---");

                // P-01: Reset & Kondisi Idle
                rst     = 1'b1;
                start   = 1'b0;
                addr    = 7'h00;
                rw      = 1'b0;
                tx_data = 8'h00;
                repeat (4) @(posedge clk_sys);
                #1;
                if ((busy !== 1'b0) || (done !== 1'b0) || (ack_error !== 1'b0) ||
                    (scl_oe !== 1'b0) || (sda_oe !== 1'b0) || (rx_data !== 8'h00) ||
                    (scl !== 1'b1) || (sda !== 1'b1)) begin
                    $display("[FAIL] P-01 Reset & Kondisi Idle");
                    err_a = err_a + 1;
                end else begin
                    $display("[PASS] P-01 Reset & Kondisi Idle");
                end
                @(negedge clk_sys);
                rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                mon_proto_en = 1'b1;
                mon_x_en     = 1'b1;
                mon_wd_en    = 1'b1;

                // P-02: Write Normal ke Multi-Target (7'h50, 7'h68, 7'h2A) & 6 Pola
                prev_err = err_a;
                for (i = 0; i < 6; i = i + 1) begin
                    cur_addr = tgt_addrs[i % 3];
                    run_txn(cur_addr, 1'b0, wr_pats[i], 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                    if (cur_addr == 7'h50) begin
                        if ((ack_error !== 1'b0) || (slv50_write_valid !== 1'b1) ||
                            (slv50_last_write_data !== wr_pats[i]) ||
                            (slv68_write_valid !== 1'b0) || (slv2a_write_valid !== 1'b0)) begin
                            $display("[FAIL] P-02 Write 7'h50 pola %02h", wr_pats[i]);
                            err_a = err_a + 1;
                        end
                    end else if (cur_addr == 7'h68) begin
                        if ((ack_error !== 1'b0) || (slv68_write_valid !== 1'b1) ||
                            (slv68_last_write_data !== wr_pats[i]) ||
                            (slv50_write_valid !== 1'b0) || (slv2a_write_valid !== 1'b0)) begin
                            $display("[FAIL] P-02 Write 7'h68 pola %02h", wr_pats[i]);
                            err_a = err_a + 1;
                        end
                    end else begin
                        if ((ack_error !== 1'b0) || (slv2a_write_valid !== 1'b1) ||
                            (slv2a_last_write_data !== wr_pats[i]) ||
                            (slv50_write_valid !== 1'b0) || (slv68_write_valid !== 1'b0)) begin
                            $display("[FAIL] P-02 Write 7'h2A pola %02h", wr_pats[i]);
                            err_a = err_a + 1;
                        end
                    end
                    repeat (2) @(posedge clk_sys);
                end
                if (err_a == prev_err)
                    $display("[PASS] P-02 Write Normal Multi-Target (7'h50, 7'h68, 7'h2A; 6 pola)");

                // P-03: Read Normal dari Multi-Target + Master NACK
                prev_err = err_a;
                for (i = 0; i < 6; i = i + 1) begin
                    cur_addr = tgt_addrs[i % 3];
                    run_txn(cur_addr, 1'b1, 8'h00, 1'b0, rd_pats[i], 2000, 1'b0, bcyc, dcyc);
                    if (cur_addr == 7'h50)
                        prev_slv_ok = (slv50_rx_master_nack === 1'b1);
                    else if (cur_addr == 7'h68)
                        prev_slv_ok = (slv68_rx_master_nack === 1'b1);
                    else
                        prev_slv_ok = (slv2a_rx_master_nack === 1'b1);
                    if ((ack_error !== 1'b0) || (rx_data !== rd_pats[i]) || !prev_slv_ok) begin
                        $display("[FAIL] P-03 Read %02h pola %02h: rx=%02h err=%b nack_ok=%b",
                                 cur_addr, rd_pats[i], rx_data, ack_error, prev_slv_ok);
                        err_a = err_a + 1;
                    end
                    repeat (2) @(posedge clk_sys);
                end
                if (err_a == prev_err)
                    $display("[PASS] P-03 Read Normal Multi-Target + Master NACK (6 pola)");

                // P-04: Gelombang 4 Kuartal, Pipeline, & Zero-Transition (7'h00 & 7'h7F)
                prev_err      = err_a;
                probe_err_cnt = 0;
                probe_p04_en  = 1'b1;
                run_txn(7'h00, 1'b0, 8'h00, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv00_write_valid !== 1'b1) || (slv00_last_write_data !== 8'h00)) begin
                    $display("[FAIL] P-04 Write zero-transition 7'h00:00");
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                run_txn(7'h7F, 1'b1, 8'h00, 1'b0, 8'hFF, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (rx_data !== 8'hFF) || (slv7f_rx_master_nack !== 1'b1)) begin
                    $display("[FAIL] P-04 Read zero-transition 7'h7F:FF");
                    err_a = err_a + 1;
                end
                probe_p04_en = 1'b0;
                if (probe_err_cnt != 0) begin
                    err_a = err_a + probe_err_cnt;
                end else if (err_a == prev_err) begin
                    $display("[PASS] P-04 Gelombang 4 Kuartal, Pipeline (48->50, 99, +1), & 7'h00/7'h7F");
                end
                repeat (2) @(posedge clk_sys);

                // P-05: Back-to-Back Normal (7'h50:12 -> 7'h68:9A -> 7'h2A:7E)
                prev_err       = err_a;
                b2b_gap_ok_cnt = 0;
                b2b_wait_start = 1'b0;
                p05_chk_b2b_en = 1'b1;
                run_txn(7'h50, 1'b0, 8'h12, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h12)) begin
                    $display("[FAIL] P-05a B2B Write 7'h50:12");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                run_txn(7'h68, 1'b1, 8'h00, 1'b0, 8'h9A, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (rx_data !== 8'h9A) || (slv68_rx_master_nack !== 1'b1)) begin
                    $display("[FAIL] P-05b B2B Read 7'h68:9A");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                run_txn(7'h2A, 1'b0, 8'h7E, 1'b0, 8'h00, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv2a_last_write_data !== 8'h7E)) begin
                    $display("[FAIL] P-05c B2B Write 7'h2A:7E");
                    err_a = err_a + 1;
                end
                p05_chk_b2b_en = 1'b0;
                if (b2b_gap_ok_cnt != 2) begin
                    $display("[FAIL] P-05 jumlah pengukuran jarak sda_oe STOP->START 51 siklus = %0d (harap 2)",
                             b2b_gap_ok_cnt);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] P-05 Back-to-Back Normal (7'h50:12 -> 7'h68:9A -> 7'h2A:7E, gap 51 siklus)");
                repeat (2) @(posedge clk_sys);

                // P-06: Input Latching (ubah input 1 siklus pasca start) & Cek Monitor S10
                prev_err = err_a;
                slv_force_data_nack = 1'b0;
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'h3D;
                start   = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start   = 1'b0;
                addr    = 7'h18; // ubah tepat 1 siklus pasca start diterima
                rw      = 1'b1;
                tx_data = 8'hC2;
                @(posedge done); #1;
                if ((ack_error !== 1'b0) || (slv50_write_valid !== 1'b1) ||
                    (slv50_last_write_data !== 8'h3D)) begin
                    $display("[FAIL] P-06 Input Latching: addr=%02h data=%02h err=%b",
                             slv50_rx_addr, slv50_last_write_data, ack_error);
                    err_a = err_a + 1;
                end
                if (mon_err_cnt != 0) begin
                    $display("[FAIL] P-06 Monitor S10 nominal mencatat %0d error", mon_err_cnt);
                    err_a = err_a + mon_err_cnt;
                end else if (err_a == prev_err) begin
                    $display("[PASS] P-06 Input Latching & Monitor Protokol Nominal S10 (0 error)");
                end
                repeat (2) @(posedge clk_sys);

                // =============================================================
                // B. SKENARIO DATA & KONDISI SALAH (JALUR A & B)
                // =============================================================
                $display("--- BAGIAN B: DATA & KONDISI SALAH (JALUR A & B) ---");

                // N-01: Write Address NACK (7'h55 dan 7'h18)
                prev_err = err_a;
                run_txn(7'h55, 1'b0, 8'hEE, 1'b0, 8'h00, 1100, 1'b0, bcyc, dcyc);
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] N-01a Write Addr NACK 7'h55");
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                run_txn(7'h18, 1'b0, 8'hEE, 1'b0, 8'h00, 1100, 1'b0, bcyc, dcyc);
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] N-01b Write Addr NACK 7'h18");
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] N-01 Write Address NACK (7'h55 & 7'h18, 1100/1101 siklus)");
                repeat (2) @(posedge clk_sys);

                // N-02: Read Address NACK (rx_data harus tetap 8'h3C)
                prev_err = err_a;
                run_txn(7'h50, 1'b1, 8'h00, 1'b0, 8'h3C, 2000, 1'b0, bcyc, dcyc);
                repeat (2) @(posedge clk_sys);
                run_txn(7'h55, 1'b1, 8'h00, 1'b0, 8'h99, 1100, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b1) || (rx_data !== 8'h3C)) begin
                    $display("[FAIL] N-02a Read Addr NACK 7'h55: rx=%02h", rx_data);
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                run_txn(7'h18, 1'b1, 8'h00, 1'b0, 8'h77, 1100, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b1) || (rx_data !== 8'h3C)) begin
                    $display("[FAIL] N-02b Read Addr NACK 7'h18: rx=%02h", rx_data);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] N-02 Read Address NACK (rx_data tetap 8'h3C)");
                repeat (2) @(posedge clk_sys);

                // N-03: Write Data NACK & Sticky ack_error
                prev_err = err_a;
                run_txn(7'h50, 1'b0, 8'h77, 1'b1, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b1) || (slv50_write_valid !== 1'b0)) begin
                    $display("[FAIL] N-03a Write Data NACK: err=%b wv=%b", ack_error, slv50_write_valid);
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                run_txn(7'h50, 1'b0, 8'h24, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h24)) begin
                    $display("[FAIL] N-03b Clear sticky ack_error: err=%b data=%02h",
                             ack_error, slv50_last_write_data);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] N-03 Write Data NACK sticky & clear oleh transaksi valid");
                repeat (2) @(posedge clk_sys);

                // N-04: Bus Busy (SDA turun tanpa SCL turun, prakondisi ack_error=1)
                prev_err = err_a;
                run_txn(7'h55, 1'b0, 8'h00, 1'b0, 8'h00, 1100, 1'b0, bcyc, dcyc);
                mon_proto_en = 1'b0; // cek 4-state X & watchdog tetap aktif
                @(negedge clk_sys);
                tb_sda_oe = 1'b1;
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'h88;
                start   = 1'b1;
                repeat (5) @(posedge clk_sys); #1;
                if ((busy !== 1'b0) || (done !== 1'b0) || (scl_oe !== 1'b0) ||
                    (sda_oe !== 1'b0) || (ack_error !== 1'b1)) begin
                    $display("[FAIL] N-04a Bus Busy reject gagal");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                tb_sda_oe = 1'b0;
                repeat (5) @(posedge clk_sys); #1;
                if ((busy !== 1'b0) || (ack_error !== 1'b1)) begin
                    $display("[FAIL] N-04b Held start setelah SDA lepas salah memicu transaksi");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start = 1'b0;
                repeat (2) @(posedge clk_sys);
                reset_monitor_state;
                mon_proto_en = 1'b1;
                if (err_a == prev_err)
                    $display("[PASS] N-04 Bus Busy silent reject, ack_error tetap 1, held start diabaikan");

                // N-05: Gangguan Input & Start Ulang di Tengah Transaksi
                prev_err = err_a;
                slv_force_data_nack = 1'b0;
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'h6B;
                start   = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                repeat (300) @(posedge clk_sys);
                @(negedge clk_sys);
                addr    = 7'h12;
                rw      = 1'b1;
                tx_data = 8'hDE;
                start   = 1'b1;
                repeat (10) @(posedge clk_sys);
                @(negedge clk_sys);
                start = 1'b0;
                @(posedge done); #1;
                if ((ack_error !== 1'b0) || (slv50_write_valid !== 1'b1) ||
                    (slv50_last_write_data !== 8'h6B)) begin
                    $display("[FAIL] N-05 Gangguan mid-txn memengaruhi data");
                    err_a = err_a + 1;
                end else begin
                    $display("[PASS] N-05 Gangguan input & start ulang saat busy==1 diabaikan");
                end
                repeat (2) @(posedge clk_sys);

                // N-06: Start Ditahan Melewati Done hingga ST_IDLE
                prev_err = err_a;
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'h4E;
                start   = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                repeat (1800) @(posedge clk_sys);
                @(negedge clk_sys);
                start = 1'b1; // tahan terus melewati done == 1
                @(posedge done); #1;
                repeat (8) @(posedge clk_sys); #1;
                if ((busy !== 1'b0) || (scl_oe !== 1'b0) || (sda_oe !== 1'b0) ||
                    (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_IDLE)) begin
                    $display("[FAIL] N-06 Start ditahan melewati done memicu transaksi ke-2");
                    err_a = err_a + 1;
                end else begin
                    $display("[PASS] N-06 Start ditahan melewati done hingga ST_IDLE diabaikan");
                end
                @(negedge clk_sys);
                start = 1'b0;
                repeat (2) @(posedge clk_sys);

                // N-07: ACK Target Terlambat (Q3) atau Terlalu Cepat Lepas (Q1 saat SCL=1, sebelum siklus 48)
                prev_err     = err_a;
                mon_proto_en = 1'b1; // (a) ditarik saat SCL=0 (Q3), protokol tetap aktif
                // (a) Terlambat: baru tarik LOW di Q3 ST_ADDR_ACK
                @(negedge clk_sys);
                addr = 7'h18; rw = 1'b0; tx_data = 8'hAA; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR_ACK) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd3) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd1));
                @(negedge clk_sys);
                tb_sda_oe = 1'b1;
                repeat (15) @(posedge clk_sys);
                @(negedge clk_sys);
                tb_sda_oe = 1'b0;
                @(posedge done); #1;
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] N-07a ACK terlambat di Q3 seharusnya terbaca NACK");
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                // (b) Terlalu cepat lepas: tarik di Q0 lalu lepas saat SCL=1 di Q1 (sebelum siklus 48)
                mon_proto_en = 1'b0; // pelepasan saat SCL=1 memicu SDA ilegal yang wajar (X & WD tetap aktif)
                @(negedge clk_sys);
                addr = 7'h18; rw = 1'b0; tx_data = 8'hAA; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR_ACK) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd0));
                @(negedge clk_sys);
                tb_sda_oe = 1'b1;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR_ACK) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd5));
                @(negedge clk_sys);
                tb_sda_oe = 1'b0;
                @(posedge done); #1;
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] N-07b ACK terlalu cepat lepas seharusnya terbaca NACK");
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] N-07 Timing ACK terlambat (Q3) & terlalu cepat lepas terbaca NACK");
                repeat (2) @(posedge clk_sys);

                // N-08: Target Menahan SDA LOW saat ST_READ_NACK & ST_STOP (Batasan Desain)
                prev_err      = err_a;
                slv_read_data = 8'h55;
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                wait (u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ_NACK);
                mon_proto_en = 1'b0; // STOP fisik tidak terbentuk (watchdog & cek X tetap aktif)
                @(negedge clk_sys);
                tb_sda_oe = 1'b1; // tahan LOW sepanjang ST_READ_NACK & ST_STOP
                @(posedge done); #1;
                if ((busy !== 1'b0) || (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_IDLE) ||
                    (ack_error !== 1'b0) || (rx_data !== 8'h55)) begin
                    $display("[FAIL] N-08 SDA ditahan LOW di STOP: b=%b st=%0d err=%b rx=%02h (harap 0/0/0/55)",
                             busy, u_dut.u_control_path.u_m05_ctrl_fsm.state, ack_error, rx_data);
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start = 1'b1; // transaksi baru harus ditolak (Bus Busy)
                repeat (4) @(posedge clk_sys); #1;
                if (busy !== 1'b0) begin
                    $display("[FAIL] N-08 Transaksi baru seharusnya ditolak selama SDA masih 0");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start     = 1'b0;
                tb_sda_oe = 1'b0;
                repeat (3) @(posedge clk_sys);
                if (err_a == prev_err)
                    $display("[PASS] N-08 SDA ditahan LOW saat STOP tidak macet & tolak txn baru (Batasan Desain)");

                // Simpan total error monitor Jalur A sebelum Jalur B
                mon_err_a = mon_err_cnt;

                // -------------------------------------------------------------
                // JALUR B: VALIDASI MONITOR (FAULT INJECTION N-09, N-10, N-11)
                // -------------------------------------------------------------
                $display("--- JALUR B: FAULT INJECTION (pesan [FAIL][MON] berikut memang diharapkan) ---");
                mon_proto_en   = 1'b1;
                mon_x_en       = 1'b0;
                mon_wd_en      = 1'b0;
                mon_fault_mode = 1'b1;
                mon_quiet      = 1'b0;
                fault_rst      = 1'b1;
                fault_scl      = 1'b1;
                fault_sda      = 1'b1;
                fault_sda_oe   = 1'b0;
                #200;
                fault_rst = 1'b0;
                #200;

                // N-09 (Fault #1): SCL gagal turun saat Mode START (7000 ns)
                prev_mon = mon_err_cnt;
                fault_sda = 1'b0;
                #7000;
                fault_scl = 1'b0;
                #5000;
                fault_scl = 1'b1;
                #5000;
                fault_sda = 1'b1;
                #200;
                if (mon_err_cnt > prev_mon) begin
                    $display("[PASS] N-09 (Jalur B) Monitor menangkap START abnormal (+%0d error)",
                             mon_err_cnt - prev_mon);
                end else begin
                    $display("[FAIL] N-09 (Jalur B) Monitor GAGAL menangkap START abnormal");
                    err_b = err_b + 1;
                end
                fault_rst = 1'b1; #200; fault_rst = 1'b0; #200;

                // N-10 (Fault #2): SDA berubah saat SCL HIGH di tengah Mode Bit
                prev_mon  = mon_err_cnt;
                fault_sda = 1'b0; // START valid
                #5000;
                fault_scl = 1'b0;
                #5000;
                fault_scl = 1'b1;
                #2000;
                fault_sda = 1'b1; // pelanggaran: SDA naik saat SCL=1 (STOP prematur)
                #1000;
                fault_sda = 1'b0; // pelanggaran kedua: START ganda saat SCL=1
                #2000;
                fault_scl = 1'b0;
                #500;
                if (mon_err_cnt > prev_mon) begin
                    $display("[PASS] N-10 (Jalur B) Monitor menangkap perubahan SDA saat SCL=1 (+%0d error)",
                             mon_err_cnt - prev_mon);
                end else begin
                    $display("[FAIL] N-10 (Jalur B) Monitor GAGAL menangkap perubahan SDA saat SCL=1");
                    err_b = err_b + 1;
                end
                fault_rst = 1'b1; fault_scl = 1'b1; fault_sda = 1'b1; #200; fault_rst = 1'b0; #200;

                // N-11 (Fault #3): Frame terpotong hanya 5 pulsa SCL sebelum STOP
                prev_mon  = mon_err_cnt;
                fault_sda = 1'b0; // START valid
                #5000;
                fault_scl = 1'b0; // fall #1 (START Q3)
                for (i = 0; i < 5; i = i + 1) begin
                    #5000; fault_scl = 1'b1;
                    #5000; fault_scl = 1'b0; // fall #2..#6
                end
                #5000;
                fault_scl = 1'b1;
                #5000;
                fault_sda = 1'b1; // STOP setelah 5 bit saja
                #200;
                if (mon_err_cnt > prev_mon) begin
                    $display("[PASS] N-11 (Jalur B) Monitor menangkap frame < 8 bit (+%0d error)",
                             mon_err_cnt - prev_mon);
                end else begin
                    $display("[FAIL] N-11 (Jalur B) Monitor GAGAL menangkap frame < 8 bit");
                    err_b = err_b + 1;
                end

                // Kembalikan monitor ke mode Jalur A (protokol, 4-state X, & watchdog aktif)
                mon_fault_mode = 1'b0;
                mon_quiet      = 1'b0;
                mon_proto_en   = 1'b0;
                mon_x_en       = 1'b1;
                mon_wd_en      = 1'b1;
                mon_err_cnt    = mon_err_a;
                do_sync_reset(3);
                mon_proto_en   = 1'b1;

                // =============================================================
                // C. SKENARIO EXTREME CASES (JALUR A & C)
                // =============================================================
                $display("--- BAGIAN C: EXTREME CASES (JALUR A & C) ---");

                // E-01: Reset di Tengah Seluruh 8 State Aktif + Pemulihan
                prev_err = err_a;
                for (ph = 0; ph < 8; ph = ph + 1) begin
                    slv_force_data_nack = 1'b0;
                    @(negedge clk_sys);
                    addr = 7'h50;
                    if ((ph == 5) || (ph == 6)) begin
                        rw            = 1'b1;
                        tx_data       = 8'h00;
                        slv_read_data = 8'h00; // Target aktif menarik SDA=0
                    end else begin
                        rw      = 1'b0;
                        tx_data = 8'hF0;
                    end
                    start = 1'b1;
                    @(posedge clk_sys); #1;
                    @(negedge clk_sys);
                    start = 1'b0;

                    case (ph)
                        0: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_START) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd2));
                        1: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1));
                        2: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR_ACK) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd2));
                        3: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_WRITE) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1));
                        4: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_WRITE_ACK) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd2));
                        5: begin
                               wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                                     (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd2) &&
                                     (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd5));
                               if ((slave50_sda_oe !== 1'b1) ||
                                   (u_dut.u_datapath.u_m09_sda_samp.sda_sample !== 1'b0)) begin
                                   $display("[FAIL] E-01 ST_READ prakondisi Target SDA=0/sample=0 tidak terpenuhi");
                                   err_a = err_a + 1;
                               end
                           end
                        6: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ_NACK) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1));
                        7: wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_STOP) &&
                                 (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1));
                        default: begin end
                    endcase

                    @(negedge clk_sys);
                    mon_proto_en = 1'b0; // matikan cek protokol saat reset memotong frame
                    rst = 1'b1;
                    @(posedge clk_sys); #1;
                    check_all_reset_clean("E-01 Reset 8 state");
                    @(negedge clk_sys);
                    rst = 1'b0;
                    repeat (3) @(posedge clk_sys);
                    reset_monitor_state;
                    mon_proto_en = 1'b1; // aktifkan lagi untuk transaksi pemulihan

                    run_txn(7'h50, 1'b0, 8'h42, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                    if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h42)) begin
                        $display("[FAIL] E-01 Pemulihan pasca reset state aktif #%0d gagal", ph);
                        err_a = err_a + 1;
                    end
                    repeat (2) @(posedge clk_sys);
                end
                if (err_a == prev_err)
                    $display("[PASS] E-01 Reset pada seluruh 8 state aktif & pemulihan bersih");

                // E-02a: Frame Terpotong di Bit ke-5 (via Reset) + 1 Data Utuh
                prev_err = err_a;
                // Potong ST_WRITE setelah 5 bit (bit_cnt == 2)
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'hD2; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_WRITE) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd2));
                @(negedge clk_sys); mon_proto_en = 1'b0; rst = 1'b1;
                @(posedge clk_sys); #1;
                check_all_reset_clean("E-02a Write 5-bit");
                @(negedge clk_sys); rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                reset_monitor_state;
                mon_proto_en = 1'b1;
                run_txn(7'h50, 1'b0, 8'h5C, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h5C)) begin
                    $display("[FAIL] E-02a Sambung Write 8'h5C gagal");
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                // Potong ST_READ setelah 5 bit (saat SDA=0)
                slv_read_data = 8'h00;
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd2));
                @(negedge clk_sys); mon_proto_en = 1'b0; rst = 1'b1;
                @(posedge clk_sys); #1;
                check_all_reset_clean("E-02a Read 5-bit");
                @(negedge clk_sys); rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                reset_monitor_state;
                mon_proto_en = 1'b1;
                run_txn(7'h50, 1'b1, 8'h00, 1'b0, 8'hA3, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (rx_data !== 8'hA3)) begin
                    $display("[FAIL] E-02a Sambung Read 8'hA3 gagal: rx=%02h", rx_data);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-02a Frame terpotong di bit ke-5 (via reset) + 1 transaksi utuh");
                repeat (2) @(posedge clk_sys);

                // E-02b: Target Hanya Mengirim 5 Bit (salah panjang bit) + 1 Data Utuh
                prev_err      = err_a;
                slv_read_data = 8'hA8; // 10101_000 -> setelah bit ke-5 dilepas jadi 10101_111 (8'hAF)
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd2));
                tb_cut_slv50_oe = 1'b1;
                @(posedge done); #1;
                tb_cut_slv50_oe = 1'b0;
                if ((rx_data !== 8'hAF) || (ack_error !== 1'b0)) begin
                    $display("[FAIL] E-02b rx_data=%02h ack_error=%b (harap AF / 0)", rx_data, ack_error);
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                run_txn(7'h50, 1'b0, 8'h66, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h66)) begin
                    $display("[FAIL] E-02b Transaksi normal lanjutan gagal");
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-02b Target kirim 5 bit (rx=8'hAF) + 1 txn normal sukses (Batasan Desain)");
                repeat (2) @(posedge clk_sys);

                // E-03: Jalur SCL Eksternal Macet (stuck HIGH di START & stuck LOW di STOP)
                prev_err     = err_a;
                mon_proto_en = 1'b0; // watchdog & cek X tetap aktif
                // (a) SCL macet HIGH sejak Q3 ST_START sampai transaksi selesai
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h33; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_START) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd2));
                tb_scl_stuck_high = 1'b1;
                @(posedge done); #1;
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] E-03a SCL macet HIGH saat START seharusnya ack_error=1");
                    err_a = err_a + 1;
                end
                tb_scl_stuck_high = 1'b0;
                do_sync_reset(3);
                // (b) SCL stuck LOW sepanjang ST_STOP
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h33; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait (u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_STOP);
                tb_scl_force_low = 1'b1;
                @(posedge done); #1;
                if ((busy !== 1'b0) || (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_IDLE)) begin
                    $display("[FAIL] E-03b SCL macet LOW saat STOP membuat FSM macet");
                    err_a = err_a + 1;
                end
                tb_scl_force_low = 1'b0;
                do_sync_reset(3);
                if (err_a == prev_err)
                    $display("[PASS] E-03 SCL eksternal macet HIGH/LOW tidak deadlock (Batasan Desain)");

                // E-04a: Start Hanya 1 Siklus Setelah Reset saat Bus Sibuk (Batasan Desain)
                prev_err     = err_a;
                mon_proto_en = 1'b0; // watchdog & cek X tetap aktif
                @(negedge clk_sys);
                tb_sda_oe = 1'b1;
                rst       = 1'b1;
                start     = 1'b0;
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                rst = 1'b0;
                @(posedge clk_sys); // tepat 1 siklus setelah rst=0
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h11; start = 1'b1;
                @(posedge clk_sys); #1;
                if (busy !== 1'b1) begin
                    $display("[FAIL] E-04a Ekspektasi Batasan Desain: busy seharusnya 1 saat jeda 1 siklus pasca-reset");
                    err_a = err_a + 1;
                end else begin
                    $display("[PASS] E-04a Jeda 1 siklus pasca-reset saat sda=0 lolos (Batasan Desain)");
                end
                do_sync_reset(3);

                // E-04b: Batas Jeda 1 Siklus vs >= 2 Siklus Saat Bus Baru Bebas
                prev_err = err_a;
                @(negedge clk_sys);
                tb_sda_oe = 1'b1;
                repeat (4) @(posedge clk_sys);
                @(negedge clk_sys);
                tb_sda_oe = 1'b0; // bus naik 0 -> 1
                @(posedge clk_sys); // jeda 1 siklus (sda_sync_1 masih 0)
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h22; start = 1'b1;
                @(posedge clk_sys); #1;
                if (busy !== 1'b0) begin
                    $display("[FAIL] E-04b Jeda 1 siklus setelah SDA naik seharusnya ditolak");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start = 1'b0;
                repeat (2) @(posedge clk_sys);
                reset_monitor_state;
                mon_proto_en = 1'b1; // aktif kembali untuk transaksi normal
                run_txn(7'h50, 1'b0, 8'h22, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h22)) begin
                    $display("[FAIL] E-04b Transaksi setelah jeda >= 2 siklus gagal");
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-04b Batas jeda 2-FF bus bebas (1 siklus tolak, >=2 siklus terima)");
                repeat (2) @(posedge clk_sys);

                // E-05: Glitch Sempit (< 100 ns) Relatif Tepi Clock Siklus ke-48
                prev_err      = err_a;
                mon_proto_en  = 1'b0; // watchdog & cek X tetap aktif
                slv_read_data = 8'hFF;
                // (a) Glitch jatuh murni di antara 2 tepi clock (+21..+61 ns setelah posedge clk_cnt=22->23)
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd7) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd23));
                #20;
                sda_in_ovrd_val = 1'b0;
                sda_in_ovrd_en  = 1'b1;
                #40;
                sda_in_ovrd_en  = 1'b0;
                @(posedge done); #1;
                if ((rx_data !== 8'hFF) || (ack_error !== 1'b0)) begin
                    $display("[FAIL] E-05a Glitch di antara 2 tepi clock merusak data: rx=%02h", rx_data);
                    err_a = err_a + 1;
                end
                repeat (2) @(posedge clk_sys);
                // (b) Glitch melintasi posedge akhir siklus ke-48 (+81..+121 ns)
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd7) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd23));
                #80;
                sda_in_ovrd_val = 1'b0;
                sda_in_ovrd_en  = 1'b1;
                #40;
                sda_in_ovrd_en  = 1'b0;
                @(posedge done); #1;
                if ((rx_data !== 8'h7F) || (ack_error !== 1'b0)) begin
                    $display("[FAIL] E-05b Glitch lintas tepi siklus 48: rx=%02h (harap 7F)", rx_data);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-05 Glitch <100 ns: (a) lolos rx=FF, (b) lintas tepi 48 rx=7F (Batasan Desain)");
                repeat (2) @(posedge clk_sys);

                // E-06a: Balapan Reset & Start (start=1 tertahan saat rst: 1 -> 0)
                prev_err     = err_a;
                reset_monitor_state;
                mon_proto_en = 1'b1;
                @(negedge clk_sys);
                rst = 1'b1; start = 1'b1; addr = 7'h50; rw = 1'b0; tx_data = 8'h81;
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                rst = 1'b0;
                @(posedge clk_sys); #1;
                if ((busy !== 1'b1) || (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_START)) begin
                    $display("[FAIL] E-06a Start tertahan saat lepas reset seharusnya langsung jalan");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start = 1'b0;
                @(posedge done); #1;
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h81)) begin
                    $display("[FAIL] E-06a Transaksi pasca race rst/start tidak bersih");
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-06a Start tertahan saat lepas reset langsung memicu txn (Batasan Desain)");
                repeat (2) @(posedge clk_sys);

                // E-06b: Balapan Start Tepat di rx_capture_en & done_set (siklus ke-99)
                prev_err      = err_a;
                slv_read_data = 8'hC5;
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait (u_dut.u_control_path.u_m05_ctrl_fsm.rx_capture_en === 1'b1);
                @(negedge clk_sys);
                start = 1'b1;
                @(posedge clk_sys); #1;
                if ((rx_data !== 8'hC5) || (busy !== 1'b1) ||
                    (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_READ_NACK)) begin
                    $display("[FAIL] E-06b Start di rx_capture_en mengganggu Read: rx=%02h", rx_data);
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                start = 1'b0;
                wait (u_dut.u_control_path.u_m05_ctrl_fsm.done_set === 1'b1);
                @(negedge clk_sys);
                start = 1'b1;
                @(posedge clk_sys); #1;
                if ((done !== 1'b1) || (busy !== 1'b0) ||
                    (u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_IDLE)) begin
                    $display("[FAIL] E-06b Start di done_set salah memicu transaksi");
                    err_a = err_a + 1;
                end
                repeat (3) @(posedge clk_sys); #1;
                if (busy !== 1'b0) begin
                    $display("[FAIL] E-06b Start tertahan pasca done_set memicu transaksi ke-2");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys); start = 1'b0;
                if (err_a == prev_err)
                    $display("[PASS] E-06b Balapan start di rx_capture_en & done_set ditolak bersih");
                repeat (2) @(posedge clk_sys);

                // E-06c: Back-to-Back Tepat di Siklus done==1 Pasca Address NACK
                prev_err = err_a;
                run_txn(7'h55, 1'b0, 8'h00, 1'b0, 8'h00, 1100, 1'b0, bcyc, dcyc);
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] E-06c Prakondisi ack_error=1 tidak terpenuhi");
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                run_txn(7'h50, 1'b0, 8'h91, 1'b0, 8'h00, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h91)) begin
                    $display("[FAIL] E-06c B2B pasca Address NACK gagal: err=%b data=%02h",
                             ack_error, slv50_last_write_data);
                    err_a = err_a + 1;
                end
                if (err_a == prev_err)
                    $display("[PASS] E-06c Back-to-Back tepat di done==1 pasca Address NACK bersih");
                repeat (2) @(posedge clk_sys);

                // E-07: Chattering start 0-1-0-1 + pulsa 1 siklus + Stress Burst 12 txn
                prev_err = err_a;
                // (a) Chattering + pulsa 1 siklus di done==1
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h3A; start = 1'b1;
                @(posedge clk_sys); #1;
                for (i = 0; i < 500; i = i + 1) begin
                    @(negedge clk_sys);
                    start = ~start;
                    @(posedge clk_sys);
                end
                @(negedge clk_sys); start = 1'b0;
                @(posedge done); #1;
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h3A)) begin
                    $display("[FAIL] E-07a Chattering start merusak data Write 8'h3A");
                    err_a = err_a + 1;
                end
                // Pulsa tepat 1 siklus (100 ns) di done==1
                @(negedge clk_sys);
                run_txn(7'h68, 1'b0, 8'hB2, 1'b0, 8'h00, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv68_last_write_data !== 8'hB2)) begin
                    $display("[FAIL] E-07a Pulsa start 1 siklus di done==1 gagal");
                    err_a = err_a + 1;
                end
                // (b) Stress burst 12 transaksi campuran tanpa jeda IDLE
                for (i = 0; i < 12; i = i + 1) begin
                    cur_rw   = 1'b0;
                    cur_nack = 1'b0;
                    cur_data = 8'h10 + i[7:0];
                    case (i % 6)
                        0: begin cur_addr = 7'h50; cur_rw = 1'b0; cur_nack = 1'b0; end
                        1: begin cur_addr = 7'h68; cur_rw = 1'b1; cur_nack = 1'b0; end
                        2: begin cur_addr = 7'h2A; cur_rw = 1'b0; cur_nack = 1'b0; end
                        3: begin cur_addr = 7'h55; cur_rw = 1'b0; cur_nack = 1'b0; end // Addr NACK
                        4: begin cur_addr = 7'h50; cur_rw = 1'b0; cur_nack = 1'b1; end // Data NACK
                        5: begin cur_addr = 7'h18; cur_rw = 1'b1; cur_nack = 1'b0; end // Addr NACK
                        default: begin cur_addr = 7'h50; end
                    endcase
                    @(negedge clk_sys);
                    run_txn(cur_addr, cur_rw, cur_data, cur_nack, (8'hC0 + i[7:0]),
                            ((cur_addr == 7'h55) || (cur_addr == 7'h18)) ? 1100 : 2000,
                            1'b1, bcyc, dcyc);
                    if ((cur_addr == 7'h55) || (cur_addr == 7'h18) || cur_nack) begin
                        if (ack_error !== 1'b1) begin
                            $display("[FAIL] E-07b Burst #%0d harap ack_error=1", i);
                            err_a = err_a + 1;
                        end
                    end else if (cur_rw) begin
                        if ((ack_error !== 1'b0) || (rx_data !== (8'hC0 + i[7:0]))) begin
                            $display("[FAIL] E-07b Burst #%0d Read mismatch", i);
                            err_a = err_a + 1;
                        end
                    end else begin
                        if (cur_addr == 7'h50) begin
                            if ((ack_error !== 1'b0) || (slv50_write_valid !== 1'b1) ||
                                (slv50_last_write_data !== cur_data)) begin
                                $display("[FAIL] E-07b Burst #%0d Write 7'h50 mismatch: err=%b wv=%b data=%02h (harap %02h)",
                                         i, ack_error, slv50_write_valid, slv50_last_write_data, cur_data);
                                err_a = err_a + 1;
                            end
                        end else if (cur_addr == 7'h2A) begin
                            if ((ack_error !== 1'b0) || (slv2a_write_valid !== 1'b1) ||
                                (slv2a_last_write_data !== cur_data)) begin
                                $display("[FAIL] E-07b Burst #%0d Write 7'h2A mismatch: err=%b wv=%b data=%02h (harap %02h)",
                                         i, ack_error, slv2a_write_valid, slv2a_last_write_data, cur_data);
                                err_a = err_a + 1;
                            end
                        end else if (ack_error !== 1'b0) begin
                            $display("[FAIL] E-07b Burst #%0d Write ack_error=1", i);
                            err_a = err_a + 1;
                        end
                    end
                end
                if (err_a == prev_err)
                    $display("[PASS] E-07 Chattering start, pulsa 1 siklus, & stress burst 12 txn bersih");
                repeat (2) @(posedge clk_sys);

                // E-08: SDA Macet LOW Permanen di Tengah Fase Write (ACK palsu, Batasan Desain)
                prev_err            = err_a;
                mon_proto_en        = 1'b0; // watchdog & cek X tetap aktif
                slv_force_data_nack = 1'b0;
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'hA5; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait (u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_WRITE);
                @(negedge clk_sys);
                tb_sda_oe = 1'b1; // tahan LOW terus hingga melewati ST_WRITE_ACK & STOP
                @(posedge done); #1;
                if ((ack_error !== 1'b0) || (slv50_last_write_data !== 8'h00)) begin
                    $display("[FAIL] E-08 SDA macet LOW: err=%b data=%02h (harap err=0, data=00)",
                             ack_error, slv50_last_write_data);
                    err_a = err_a + 1;
                end else begin
                    $display("[PASS] E-08 SDA macet LOW saat Write -> ACK palsu, data=8'h00 (Batasan Desain)");
                end
                @(negedge clk_sys);
                tb_sda_oe = 1'b0;
                do_sync_reset(3);

                // E-09: Injeksi Langsung 1'bx dan 1'bz ke Port sda_in (memintas tri1 sda)
                prev_err     = err_a;
                mon_proto_en = 1'b0;
                mon_x_en     = 1'b0; // cek 4-state X dimatikan selama injeksi X/Z (watchdog tetap aktif)
                // (a) ST_IDLE dengan sda_in = 1'bx
                @(negedge clk_sys);
                sda_in_ovrd_val = 1'bx;
                sda_in_ovrd_en  = 1'b1;
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h5A; start = 1'b1;
                repeat (3) @(posedge clk_sys); #1;
                if (busy !== 1'b0) begin
                    $display("[FAIL] E-09a sda_in=1'bx di ST_IDLE tidak boleh memulai transaksi");
                    err_a = err_a + 1;
                end
                do_sync_reset(3);
                // (b) ST_IDLE dengan sda_in = 1'bz
                @(negedge clk_sys);
                sda_in_ovrd_val = 1'bz;
                sda_in_ovrd_en  = 1'b1;
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b0; tx_data = 8'h5A; start = 1'b1;
                repeat (3) @(posedge clk_sys); #1;
                if (busy !== 1'b0) begin
                    $display("[FAIL] E-09b sda_in=1'bz di ST_IDLE tidak boleh memulai transaksi");
                    err_a = err_a + 1;
                end
                do_sync_reset(3);
                // (c) ST_READ bit 7 lintas siklus 48 dengan sda_in = 1'bx + pulih via rst=1
                slv_read_data = 8'hFF;
                @(negedge clk_sys);
                addr = 7'h50; rw = 1'b1; tx_data = 8'h00; start = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys); start = 1'b0;
                wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_READ) &&
                      (u_dut.u_datapath.u_m08_bit_cnt.bit_cnt == 3'd7) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.q_step == 2'd1) &&
                      (u_dut.u_datapath.u_m04_baud_cnt.clk_cnt == 5'd23));
                #80;
                sda_in_ovrd_val = 1'bx;
                sda_in_ovrd_en  = 1'b1;
                #40;
                sda_in_ovrd_en  = 1'b0;
                @(posedge done); #1;
                if (rx_data[7] !== 1'bx) begin
                    $display("[FAIL] E-09c Propagasi 1'bx pada Read bit 7 tidak terdeteksi: rx=%b", rx_data);
                    err_a = err_a + 1;
                end
                @(negedge clk_sys);
                rst = 1'b1;
                @(posedge clk_sys); #1;
                check_all_reset_clean("E-09c Pulih pasca 1'bx");
                @(negedge clk_sys);
                rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                if (err_a == prev_err)
                    $display("[PASS] E-09 Override 1'bx/1'bz pada sda_in & pemulihan bersih (Batasan Desain)");

                // -------------------------------------------------------------
                // E-10 (JALUR C): Force State Ilegal FSM (4'd9..4'd15)
                // -------------------------------------------------------------
                prev_err     = err_c;
                mon_proto_en = 1'b0;
                mon_wd_en    = 1'b0; // dimatikan agar tidak terpicu busy tertahan 1
                mon_x_en     = 1'b1; // cek 4-state X tetap aktif
                for (ill_st = 9; ill_st <= 15; ill_st = ill_st + 1) begin
                    for (q_sel = 0; q_sel < 2; q_sel = q_sel + 1) begin
                        @(negedge clk_sys);
                        addr = 7'h50; rw = 1'b0; tx_data = 8'hAA; start = 1'b1;
                        @(posedge clk_sys); #1;
                        @(negedge clk_sys); start = 1'b0;
                        wait ((u_dut.u_control_path.u_m05_ctrl_fsm.state == ST_ADDR) &&
                              (u_dut.u_datapath.u_m04_baud_cnt.q_step == (q_sel ? 2'd3 : 2'd0)));
                        @(negedge clk_sys);
                        force u_dut.u_control_path.u_m05_ctrl_fsm.state = ill_st[3:0];
                        #1;
                        if ((u_dut.u_control_path.u_m05_ctrl_fsm.timer_en !== 1'b0) ||
                            (u_dut.u_control_path.u_m05_ctrl_fsm.scl_drive_low !== 1'b0) ||
                            (u_dut.u_control_path.u_m05_ctrl_fsm.sda_mode !== 2'b00) ||
                            (u_dut.u_control_path.u_m05_ctrl_fsm.done_set !== 1'b0)) begin
                            $display("[FAIL] E-10 (Jalur C) Output ilegal saat state=%0d q=%0d", ill_st, q_sel);
                            err_c = err_c + 1;
                        end
                        @(posedge clk_sys); #1;
                        @(negedge clk_sys);
                        release u_dut.u_control_path.u_m05_ctrl_fsm.state;
                        @(posedge clk_sys); #1;
                        if ((u_dut.u_control_path.u_m05_ctrl_fsm.state !== ST_IDLE) ||
                            (u_dut.u_control_path.u_m05_ctrl_fsm.timer_en !== 1'b0) ||
                            (scl_oe !== 1'b0) || (sda_oe !== 1'b0) ||
                            (done !== 1'b0) || (busy !== 1'b1)) begin
                            $display("[FAIL] E-10 (Jalur C) Gagal pulih ke ST_IDLE dari state=%0d q=%0d", ill_st, q_sel);
                            err_c = err_c + 1;
                        end

                        // Pemulihan flag busy: 9..11 via rst, 12..15 via transaksi baru
                        if (ill_st <= 11) begin
                            @(negedge clk_sys); rst = 1'b1;
                            @(posedge clk_sys); #1;
                            if (busy !== 1'b0) begin
                                $display("[FAIL] E-10 (Jalur C) busy tidak 0 pasca rst (state=%0d)", ill_st);
                                err_c = err_c + 1;
                            end
                            @(negedge clk_sys); rst = 1'b0;
                            repeat (3) @(posedge clk_sys);
                        end else begin
                            repeat (3) @(posedge clk_sys);
                            run_txn(7'h50, 1'b0, 8'h5A, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                            if ((busy !== 1'b0) || (ack_error !== 1'b0) ||
                                (slv50_last_write_data !== 8'h5A)) begin
                                $display("[FAIL] E-10 (Jalur C) busy gagal pulih lewat txn baru (state=%0d)", ill_st);
                                err_c = err_c + 1;
                            end
                            repeat (2) @(posedge clk_sys);
                        end
                    end
                end
                if (err_c == prev_err)
                    $display("[PASS] E-10 (Jalur C) State ilegal 4'd9..4'd15 (q0/q3) & pemulihan busy bersih");

                // Perbarui total error monitor/watchdog/4-state Jalur A (termasuk Bagian C)
                mon_err_a = mon_err_cnt;

                // =============================================================
                // RINGKASAN AKHIR PER JALUR
                // =============================================================
                repeat (5) @(posedge clk_sys);
                $display("==========================================================");
                $display("RINGKASAN: Jalur A err=%0d (mon_err=%0d) | Jalur B err=%0d | Jalur C err=%0d",
                         err_a, mon_err_a, err_b, err_c);
                if ((err_a == 0) && (mon_err_a == 0) && (err_b == 0) && (err_c == 0)) begin
                    $display("RESULT: tb_i2c_master_top_testplan PASS (31 skenario, 0 error)");
                end else begin
                    $display("RESULT: tb_i2c_master_top_testplan FAIL (total error=%0d)",
                             err_a + mon_err_a + err_b + err_c);
                end
                $display("==========================================================");
                $finish;
            end

            // Global timeout 40 ms agar simulasi tidak pernah menggantung tanpa akhir
            initial begin
                #40_000_000;
                $display("==========================================================");
                $display("RESULT: tb_i2c_master_top_testplan FAIL (global timeout @ %0t)", $time);
                $display("==========================================================");
                $finish;
            end
        end
    endgenerate

    // Mux override langsung ke port sda_in (diletakkan setelah tb_env agar bebas warning VRFC 10-8913)
    assign sda_in = tb_env.sda_in_ovrd_en ? tb_env.sda_in_ovrd_val : sda;

endmodule
