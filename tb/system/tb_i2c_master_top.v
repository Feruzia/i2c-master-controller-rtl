`timescale 1ns / 1ps

module tb_i2c_master_top;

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

    // Pemodelan bus open-drain (driver master)
    assign scl    = scl_oe ? 1'b0 : 1'bz;
    assign sda    = sda_oe ? 1'b0 : 1'bz;
    assign sda_in = sda;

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
    // Berisi model slave, driver bus paksa, monitor protokol/timing/X, watchdog
    // =========================================================================
    generate
        if (1) begin : tb_env
            reg  [7:0] slv_read_data;
            reg        slv_force_data_nack;
            reg        tb_sda_oe;
            reg        monitor_en;

            wire       slave_sda_oe;
            wire [6:0] slv_rx_addr;
            wire [7:0] slv_last_write_data;
            wire       slv_write_valid;
            wire       slv_rx_master_nack;

            wire       slave_mpu_sda_oe;
            wire [6:0] slv_mpu_rx_addr;
            wire [7:0] slv_mpu_last_write_data;
            wire       slv_mpu_write_valid;
            wire       slv_mpu_rx_master_nack;

            // Driver open-drain tambahan pada tri1 sda (tidak pakai | agar 1'bx tidak tertutup)
            assign sda = slave_sda_oe     ? 1'b0 : 1'bz;
            assign sda = slave_mpu_sda_oe ? 1'b0 : 1'bz;
            assign sda = tb_sda_oe        ? 1'b0 : 1'bz;

            i2c_slave_model #(
                .SLAVE_ADDR (7'h50)
            ) u_slave (
                .scl             (scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave_sda_oe),
                .rx_addr         (slv_rx_addr),
                .last_write_data (slv_last_write_data),
                .write_valid     (slv_write_valid),
                .rx_master_nack  (slv_rx_master_nack)
            );

            // Target kedua: alamat 7-bit MPU-6050 (AD0 = 0 -> 7'h68 = 110_1000)
            i2c_slave_model #(
                .SLAVE_ADDR (7'h68)
            ) u_slave_mpu (
                .scl             (scl),
                .sda             (sda),
                .rst             (rst),
                .read_data       (slv_read_data),
                .force_data_nack (slv_force_data_nack),
                .slave_sda_oe    (slave_mpu_sda_oe),
                .rx_addr         (slv_mpu_rx_addr),
                .last_write_data (slv_mpu_last_write_data),
                .write_valid     (slv_mpu_write_valid),
                .rx_master_nack  (slv_mpu_rx_master_nack)
            );

            // Counter error global & monitor belakang layar
            integer err_cnt;
            integer mon_err_cnt;
            integer wd_cnt;
            integer start_cnt_txn;
            integer stop_cnt_txn;
            integer scl_pulse_cnt;
            reg     in_txn;
            reg     master_sda_chg_valid;
            reg     wait_hd_dat;
            realtime t_scl_rise;
            realtime t_scl_fall;
            realtime t_sda_start;
            realtime t_master_sda_chg;

            task reset_monitor_state;
                begin
                    in_txn               = 1'b0;
                    start_cnt_txn        = 0;
                    stop_cnt_txn         = 0;
                    scl_pulse_cnt        = 0;
                    master_sda_chg_valid = 1'b0;
                    wait_hd_dat          = 1'b0;
                    t_scl_rise           = 0.0;
                    t_scl_fall           = 0.0;
                    t_sda_start          = 0.0;
                    t_master_sda_chg     = 0.0;
                    wd_cnt               = 0;
                end
            endtask

            // Watchdog & cek propagasi 1'bx (4-state) pada setiap posedge clk_sys
            always @(posedge clk_sys) begin
                if (rst) begin
                    reset_monitor_state;
                end else begin
                    // Watchdog: hitung saat busy==1, reset saat busy==0 atau done==1
                    if (!busy || done) begin
                        wd_cnt = 0;
                    end else begin
                        wd_cnt = wd_cnt + 1;
                        if (wd_cnt > 2100) begin
                            $display("[FAIL][MON] Watchdog timeout (>2100 siklus tanpa done) @ t=%0t", $time);
                            mon_err_cnt = mon_err_cnt + 1;
                            wd_cnt = 0;
                        end
                    end

                    // Cek tidak ada X pada bus dan output penting pasca-reset
                    if (monitor_en) begin
                        if ((scl === 1'bx) || (sda === 1'bx)) begin
                            $display("[FAIL][MON] Terdeteksi X pada bus (scl=%b sda=%b) @ t=%0t", scl, sda, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        if ((busy === 1'bx) || (done === 1'bx) || (ack_error === 1'bx) ||
                            (scl_oe === 1'bx) || (sda_oe === 1'bx)) begin
                            $display("[FAIL][MON] Terdeteksi X pada output DUT @ t=%0t", $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                end
            end

            // Deteksi START & STOP (per transaksi) + cek perubahan ilegal SDA saat SCL=1
            always @(negedge sda) begin
                if (monitor_en && !rst && (scl === 1'b1)) begin
                    if (in_txn) begin
                        $display("[FAIL][MON] Deteksi >1 START tanpa STOP @ t=%0t", $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    in_txn        = 1'b1;
                    start_cnt_txn = start_cnt_txn + 1;
                    scl_pulse_cnt = 0;
                    t_sda_start   = $realtime;
                end
            end

            always @(posedge sda) begin
                if (monitor_en && !rst && (scl === 1'b1)) begin
                    stop_cnt_txn = stop_cnt_txn + 1;
                    if (!in_txn || (start_cnt_txn != 1) || (stop_cnt_txn != 1)) begin
                        $display("[FAIL][MON] Urutan START/STOP tidak valid (S=%0d P=%0d) @ t=%0t",
                                 start_cnt_txn, stop_cnt_txn, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    if ((t_scl_rise > 0.0) && (($realtime - t_scl_rise) != 5000.0)) begin
                        $display("[FAIL][MON] t_SU;STO = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                 $realtime - t_scl_rise, $time);
                        mon_err_cnt = mon_err_cnt + 1;
                    end
                    in_txn               = 1'b0;
                    start_cnt_txn        = 0;
                    stop_cnt_txn         = 0;
                    master_sda_chg_valid = 1'b0;
                    wait_hd_dat          = 1'b0;
                end
            end

            // Monitor timing SCL: t_LOW, t_HIGH (khusus data & ACK), t_HD;STA, t_SU;DAT
            always @(posedge scl) begin
                if (monitor_en && !rst && in_txn) begin
                    t_scl_rise = $realtime;
                    if (scl_pulse_cnt > 0) begin
                        if (($realtime - t_scl_fall) != 5000.0) begin
                            $display("[FAIL][MON] t_LOW = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                     $realtime - t_scl_fall, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                    if (master_sda_chg_valid) begin
                        if (($realtime - t_master_sda_chg) < 2500.0) begin
                            $display("[FAIL][MON] t_SU;DAT = %0.1f ns (< 2500.0 ns) @ t=%0t",
                                     $realtime - t_master_sda_chg, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        master_sda_chg_valid = 1'b0;
                    end
                end
            end

            always @(negedge scl) begin
                if (monitor_en && !rst && in_txn) begin
                    t_scl_fall    = $realtime;
                    scl_pulse_cnt = scl_pulse_cnt + 1;
                    if (scl_pulse_cnt == 1) begin
                        if (($realtime - t_sda_start) != 5000.0) begin
                            $display("[FAIL][MON] t_HD;STA = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                     $realtime - t_sda_start, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end else begin
                        if (($realtime - t_scl_rise) != 5000.0) begin
                            $display("[FAIL][MON] t_HIGH = %0.1f ns (harap 5000.0 ns) @ t=%0t",
                                     $realtime - t_scl_rise, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                    end
                    wait_hd_dat = 1'b1;
                end
            end

            // Monitor t_SU;DAT & t_HD;DAT langsung pada transisi sda_oe master saat SCL == 0
            always @(sda_oe) begin
                if (monitor_en && !rst && in_txn && (scl === 1'b0)) begin
                    t_master_sda_chg     = $realtime;
                    master_sda_chg_valid = 1'b1;
                    if (wait_hd_dat) begin
                        if (($realtime - t_scl_fall) < 2500.0) begin
                            $display("[FAIL][MON] t_HD;DAT = %0.1f ns (< 2500.0 ns) @ t=%0t",
                                     $realtime - t_scl_fall, $time);
                            mon_err_cnt = mon_err_cnt + 1;
                        end
                        wait_hd_dat = 1'b0;
                    end
                end
            end

            // Task bantu transaksi: kirim pulsa start dan hitung durasi busy & posisi done
            task run_txn;
                input  [6:0] t_addr;
                input        t_rw;
                input  [7:0] t_wdata;
                input        t_nack_data;
                input  [7:0] t_rdata;
                input integer exp_busy_cyc;
                input        already_at_done;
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
                        $display("[FAIL] Durasi transaksi: busy=%0d (harap %0d), done@%0d (harap %0d)",
                                 out_busy_cyc, exp_busy_cyc, out_done_cyc, exp_busy_cyc + 1);
                        err_cnt = err_cnt + 1;
                    end
                end
            endtask

            // =================================================================
            // SEKUENS 11 SKENARIO UJI SISTEM
            // =================================================================
            initial begin : main_seq
                integer i;
                integer bcyc;
                integer dcyc;
                integer prev_err;
                reg [7:0] wr_pats  [0:3];
                reg [7:0] rd_pats  [0:3];
                reg [6:0] wr_addrs [0:3];
                reg [6:0] rd_addrs [0:3];

                wr_pats[0]  = 8'hA5; wr_pats[1]  = 8'h00; wr_pats[2]  = 8'hFF; wr_pats[3]  = 8'h5A;
                rd_pats[0]  = 8'hC3; rd_pats[1]  = 8'h00; rd_pats[2]  = 8'hFF; rd_pats[3]  = 8'h3C;
                wr_addrs[0] = 7'h50; wr_addrs[1] = 7'h50; wr_addrs[2] = 7'h68; wr_addrs[3] = 7'h68;
                rd_addrs[0] = 7'h50; rd_addrs[1] = 7'h50; rd_addrs[2] = 7'h68; rd_addrs[3] = 7'h68;

                err_cnt             = 0;
                mon_err_cnt         = 0;
                tb_sda_oe           = 1'b0;
                slv_read_data       = 8'h00;
                slv_force_data_nack = 1'b0;
                monitor_en          = 1'b0;
                reset_monitor_state;

                // -------------------------------------------------------------
                // Skenario 1: Reset & Idle
                // -------------------------------------------------------------
                rst     = 1'b1;
                start   = 1'b0;
                addr    = 7'h00;
                rw      = 1'b0;
                tx_data = 8'h00;
                repeat (4) @(posedge clk_sys);
                #1;
                if ((scl_oe !== 1'b0) || (sda_oe !== 1'b0) || (busy !== 1'b0) ||
                    (done !== 1'b0) || (ack_error !== 1'b0) || (rx_data !== 8'h00)) begin
                    $display("[FAIL] S1 Reset & Idle");
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S1 Reset & Idle");
                end

                // Lepas reset & tunggu >= 2 siklus agar 2-FF sync mencerminkan bus idle
                @(negedge clk_sys);
                rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                monitor_en = 1'b1;

                // -------------------------------------------------------------
                // Skenario 2: Write Normal (4 pola: 7'h50 & 7'h68/MPU-6050)
                // -------------------------------------------------------------
                prev_err = err_cnt;
                for (i = 0; i < 4; i = i + 1) begin
                    run_txn(wr_addrs[i], 1'b0, wr_pats[i], 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                    if (wr_addrs[i] == 7'h50) begin
                        if ((ack_error !== 1'b0) || (slv_write_valid !== 1'b1) ||
                            (slv_rx_addr !== 7'h50) || (slv_last_write_data !== wr_pats[i]) ||
                            (slv_mpu_write_valid !== 1'b0)) begin
                            $display("[FAIL] S2 Write Normal (7'h50) pola %0h: err=%b wv=%b addr=%h data=%h mpu_wv=%b",
                                     wr_pats[i], ack_error, slv_write_valid, slv_rx_addr, slv_last_write_data, slv_mpu_write_valid);
                            err_cnt = err_cnt + 1;
                        end
                    end else begin
                        if ((ack_error !== 1'b0) || (slv_mpu_write_valid !== 1'b1) ||
                            (slv_mpu_rx_addr !== 7'h68) || (slv_mpu_last_write_data !== wr_pats[i]) ||
                            (slv_write_valid !== 1'b0)) begin
                            $display("[FAIL] S2 Write Normal (7'h68) pola %0h: err=%b wv=%b addr=%h data=%h t50_wv=%b",
                                     wr_pats[i], ack_error, slv_mpu_write_valid, slv_mpu_rx_addr, slv_mpu_last_write_data, slv_write_valid);
                            err_cnt = err_cnt + 1;
                        end
                    end
                    repeat (2) @(posedge clk_sys);
                end
                if (err_cnt == prev_err)
                    $display("[PASS] S2 Write Normal (4 pola: 7'h50 & 7'h68/MPU-6050, 2000/2001 siklus)");

                // -------------------------------------------------------------
                // Skenario 3: Read Normal (4 pola: 7'h50 & 7'h68/MPU-6050 + Master NACK)
                // -------------------------------------------------------------
                prev_err = err_cnt;
                for (i = 0; i < 4; i = i + 1) begin
                    run_txn(rd_addrs[i], 1'b1, 8'h00, 1'b0, rd_pats[i], 2000, 1'b0, bcyc, dcyc);
                    if (rd_addrs[i] == 7'h50) begin
                        if ((ack_error !== 1'b0) || (rx_data !== rd_pats[i]) || (slv_rx_master_nack !== 1'b1)) begin
                            $display("[FAIL] S3 Read Normal (7'h50) pola %0h: rx=%h err=%b nack=%b",
                                     rd_pats[i], rx_data, ack_error, slv_rx_master_nack);
                            err_cnt = err_cnt + 1;
                        end
                    end else begin
                        if ((ack_error !== 1'b0) || (rx_data !== rd_pats[i]) || (slv_mpu_rx_master_nack !== 1'b1)) begin
                            $display("[FAIL] S3 Read Normal (7'h68) pola %0h: rx=%h err=%b nack=%b",
                                     rd_pats[i], rx_data, ack_error, slv_mpu_rx_master_nack);
                            err_cnt = err_cnt + 1;
                        end
                    end
                    repeat (2) @(posedge clk_sys);
                end
                if (err_cnt == prev_err)
                    $display("[PASS] S3 Read Normal (4 pola: 7'h50 & 7'h68/MPU-6050, Master NACK=1, 2000/2001 siklus)");

                // -------------------------------------------------------------
                // Skenario 4: Write Address NACK
                // -------------------------------------------------------------
                run_txn(7'h55, 1'b0, 8'hEE, 1'b0, 8'h00, 1100, 1'b0, bcyc, dcyc);
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] S4 Write Addr NACK: ack_error=%b", ack_error);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S4 Write Address NACK (1100/1101 siklus, ack_error=1)");
                end
                repeat (2) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 5: Read Address NACK (rx_data harus tetap 8'h3C)
                // -------------------------------------------------------------
                run_txn(7'h55, 1'b1, 8'h00, 1'b0, 8'h99, 1100, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b1) || (rx_data !== 8'h3C)) begin
                    $display("[FAIL] S5 Read Addr NACK: err=%b rx=%h (harap 3c)", ack_error, rx_data);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S5 Read Address NACK (rx_data tetap 3C)");
                end
                repeat (2) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 6 (bagian 1): Write Data NACK -> ack_error = 1
                // -------------------------------------------------------------
                run_txn(7'h50, 1'b0, 8'h77, 1'b1, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b1) || (slv_write_valid !== 1'b0)) begin
                    $display("[FAIL] S6 Write Data NACK: err=%b wv=%b", ack_error, slv_write_valid);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S6a Write Data NACK (ack_error=1 sticky)");
                end

                // -------------------------------------------------------------
                // Skenario 7: Bus Busy (prakondisi ack_error == 1 terpenuhi!)
                // -------------------------------------------------------------
                monitor_en = 1'b0;
                @(negedge clk_sys);
                tb_sda_oe = 1'b1; // Tarik paksa SDA LOW >= 2 siklus sebelum start
                repeat (3) @(posedge clk_sys);
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'h88;
                start   = 1'b1;
                repeat (5) @(posedge clk_sys);
                #1;
                if ((busy !== 1'b0) || (done !== 1'b0) || (scl_oe !== 1'b0) ||
                    (sda_oe !== 1'b0) || (ack_error !== 1'b1)) begin
                    $display("[FAIL] S7 Bus Busy reject: b=%b d=%b scl=%b sda=%b err=%b",
                             busy, done, scl_oe, sda_oe, ack_error);
                    err_cnt = err_cnt + 1;
                end
                // Lepas SDA sementara start ditahan 1 -> tetap tidak boleh mulai!
                @(negedge clk_sys);
                tb_sda_oe = 1'b0;
                repeat (5) @(posedge clk_sys);
                #1;
                if ((busy !== 1'b0) || (ack_error !== 1'b1)) begin
                    $display("[FAIL] S7 Held start setelah SDA lepas: b=%b err=%b", busy, ack_error);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S7 Bus Busy ditolak, ack_error tetap 1, held start diabaikan");
                end
                @(negedge clk_sys);
                start = 1'b0;
                repeat (2) @(posedge clk_sys);
                monitor_en = 1'b1;

                // Skenario 6 (bagian 2): transaksi valid berikutnya membersihkan ack_error -> 0
                run_txn(7'h50, 1'b0, 8'h24, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv_last_write_data !== 8'h24)) begin
                    $display("[FAIL] S6b Clear ack_error: err=%b data=%h", ack_error, slv_last_write_data);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S6b Transaksi valid membersihkan ack_error -> 0");
                end
                repeat (2) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 8: Mid-Transaction start & Input Berubah
                // -------------------------------------------------------------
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
                if ((ack_error !== 1'b0) || (slv_write_valid !== 1'b1) ||
                    (slv_rx_addr !== 7'h50) || (slv_last_write_data !== 8'h6B)) begin
                    $display("[FAIL] S8 Mid-txn disturb: addr=%h data=%h err=%b",
                             slv_rx_addr, slv_last_write_data, ack_error);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S8 Mid-transaction start & ubah input diabaikan penuh");
                end
                repeat (2) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 9: Back-to-Back Transactions (Write -> Read -> Write)
                // -------------------------------------------------------------
                run_txn(7'h50, 1'b0, 8'h12, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv_last_write_data !== 8'h12)) begin
                    $display("[FAIL] S9a B2B Write 12");
                    err_cnt = err_cnt + 1;
                end
                // Langsung picu Read dari 7'h68 (MPU-6050) tepat saat done == 1 (already_at_done=1)
                @(negedge clk_sys);
                run_txn(7'h68, 1'b1, 8'h00, 1'b0, 8'h9A, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (rx_data !== 8'h9A) || (slv_mpu_rx_master_nack !== 1'b1)) begin
                    $display("[FAIL] S9b B2B Read 9A (7'h68): rx=%h err=%b nack=%b",
                             rx_data, ack_error, slv_mpu_rx_master_nack);
                    err_cnt = err_cnt + 1;
                end
                // Langsung picu Write tepat saat done == 1
                @(negedge clk_sys);
                run_txn(7'h50, 1'b0, 8'h7E, 1'b0, 8'h00, 2000, 1'b1, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv_last_write_data !== 8'h7E)) begin
                    $display("[FAIL] S9c B2B Write 7E: data=%h", slv_last_write_data);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S9 Back-to-Back Write(7'h50:12)->Read(7'h68:9A)->Write(7'h50:7E) bersih");
                end
                repeat (2) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 11: Reset di Tengah Transaksi + Pemulihan
                // -------------------------------------------------------------
                slv_force_data_nack = 1'b0;
                @(negedge clk_sys);
                addr    = 7'h50;
                rw      = 1'b0;
                tx_data = 8'hF0;
                start   = 1'b1;
                @(posedge clk_sys); #1;
                @(negedge clk_sys);
                start = 1'b0;
                // Potong di tengah ST_ADDR (sekitar siklus 450)
                repeat (450) @(posedge clk_sys);
                @(negedge clk_sys);
                monitor_en = 1'b0;
                rst        = 1'b1;
                start      = 1'b0;
                reset_monitor_state;
                @(posedge clk_sys); #1;
                if ((scl_oe !== 1'b0) || (sda_oe !== 1'b0) || (busy !== 1'b0) ||
                    (done !== 1'b0) || (ack_error !== 1'b0) || (rx_data !== 8'h00) ||
                    (slave_sda_oe !== 1'b0) || (slave_mpu_sda_oe !== 1'b0)) begin
                    $display("[FAIL] S11 Mid-txn reset outputs tidak 0");
                    err_cnt = err_cnt + 1;
                end
                @(negedge clk_sys);
                rst = 1'b0;
                repeat (3) @(posedge clk_sys);
                monitor_en = 1'b1;

                // Transaksi pemulihan pasca-reset
                run_txn(7'h50, 1'b0, 8'h42, 1'b0, 8'h00, 2000, 1'b0, bcyc, dcyc);
                if ((ack_error !== 1'b0) || (slv_write_valid !== 1'b1) || (slv_last_write_data !== 8'h42)) begin
                    $display("[FAIL] S11 Recovery Write 42: err=%b data=%h", ack_error, slv_last_write_data);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] S11 Reset di tengah transaksi & pemulihan bersih");
                end
                repeat (5) @(posedge clk_sys);

                // -------------------------------------------------------------
                // Skenario 10: Laporan Monitor Protokol, Timing, X & Watchdog
                // -------------------------------------------------------------
                if (mon_err_cnt == 0) begin
                    $display("[PASS] S10 Monitor (Protokol, t_LOW, t_HIGH, t_HD;STA, t_SU;STO, t_SU;DAT, t_HD;DAT, X, Watchdog) bersih");
                end else begin
                    $display("[FAIL] S10 Monitor mencatat %0d pelanggaran", mon_err_cnt);
                    err_cnt = err_cnt + mon_err_cnt;
                end

                if (err_cnt == 0) begin
                    $display("==========================================================");
                    $display("RESULT: tb_i2c_master_top PASS (11/11 skenario, 0 error)");
                    $display("==========================================================");
                end else begin
                    $display("==========================================================");
                    $display("RESULT: tb_i2c_master_top FAIL (%0d error)", err_cnt);
                    $display("==========================================================");
                end
                $finish;
            end
        end
    endgenerate

endmodule
