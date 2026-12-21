`timescale 1ns / 1ps

module tb_i2c_master_top;

    localparam [6:0] TARGET_ADDR     = 7'h50;
    localparam [6:0] WRONG_ADDR      = 7'h3A;
    localparam       CLK_HALF_PERIOD = 50; // 10 MHz clk_sys (periode 100 ns)

    // Sinyal Antarmuka Host -> DUT
    reg        clk_sys;
    reg        rst;
    reg        start;
    reg  [6:0] addr;
    reg        rw;
    reg  [7:0] tx_data;

    // Sinyal Keluaran DUT
    wire [7:0] rx_data;
    wire       busy;
    wire       ack_error;
    wire       done;
    wire       scl_oe;
    wire       sda_oe;

    // Sinyal Kontrol Slave Model & Bus Fisik Open-Drain
    reg  [7:0] slave_tx_byte;
    reg        force_data_nack;
    reg        ext_sda_hold_low;

    wire       slave_sda_oe;
    wire [7:0] slave_rx_byte;
    wire       slave_addr_matched;
    wire       slave_master_nack;
    wire [7:0] slave_start_cnt;
    wire [7:0] slave_stop_cnt;

    wire       scl_bus;
    wire       sda_bus;
    wire       sda_in;

    // Pencatat Hasil Verifikasi
    integer err_cnt;
    integer wait_cnt;
    reg [7:0] prev_start_cnt;
    reg [7:0] prev_stop_cnt;

    // Pemodelan Bus Fisik Open-Drain dengan Pull-Up
    assign scl_bus = scl_oe ? 1'b0 : 1'b1;
    assign sda_bus = (sda_oe || slave_sda_oe || ext_sda_hold_low) ? 1'b0 : 1'b1;
    assign sda_in  = sda_bus;

    // Instansiasi DUT (Top-Level Structural RTL)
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

    // Instansiasi I2C Slave Behavioral Model
    i2c_slave_model #(
        .SLAVE_ADDR (TARGET_ADDR)
    ) u_slave (
        .clk_sys          (clk_sys),
        .rst              (rst),
        .scl_bus          (scl_bus),
        .sda_bus          (sda_bus),
        .tx_byte_in       (slave_tx_byte),
        .force_data_nack  (force_data_nack),
        .sda_oe           (slave_sda_oe),
        .rx_byte_out      (slave_rx_byte),
        .addr_matched     (slave_addr_matched),
        .master_nack_seen (slave_master_nack),
        .start_count      (slave_start_cnt),
        .stop_count       (slave_stop_cnt)
    );

    // Generator Clock 10 MHz
    initial clk_sys = 1'b0;
    always #CLK_HALF_PERIOD clk_sys = ~clk_sys;

    // Task Bantu: Menunggu Strobe done dengan Timeout
    task wait_for_done;
        output timed_out;
        begin
            timed_out = 1'b0;
            wait_cnt  = 0;
            while (!done && (wait_cnt < 3000)) begin
                @(posedge clk_sys);
                #1;
                wait_cnt = wait_cnt + 1;
            end
            if (!done) begin
                timed_out = 1'b1;
            end
        end
    endtask

    // Task Bantu: Memicu Transaksi Baru (Menjaga Input Stabil hingga Latch M3)
    task launch_tx;
        input [6:0] t_addr;
        input       t_rw;
        input [7:0] t_data;
        begin
            @(negedge clk_sys);
            addr    = t_addr;
            rw      = t_rw;
            tx_data = t_data;
            start   = 1'b1;

            @(negedge clk_sys);
            start   = 1'b0;

            // Tahan addr, rw, tx_data 1 siklus tambahan agar M3 mengunci di ST_START (clk_cnt=0)
            @(negedge clk_sys);
        end
    endtask

    reg tx_timeout;

    initial begin
        err_cnt          = 0;
        rst              = 1'b1;
        start            = 1'b0;
        addr             = 7'd0;
        rw               = 1'b0;
        tx_data          = 8'd0;
        slave_tx_byte    = 8'h3C;
        force_data_nack  = 1'b0;
        ext_sda_hold_low = 1'b0;

        $display("============================================================");
        $display("  SYSTEM-LEVEL VERIFICATION: i2c_master_top (13 MODULES)");
        $display("============================================================");

        // ------------------------------------------------------------
        // TC1: Reset Awal & Kondisi Idle
        // ------------------------------------------------------------
        repeat (5) @(posedge clk_sys);
        @(negedge clk_sys);
        rst = 1'b0;
        repeat (5) @(posedge clk_sys);
        #1;

        if ((busy !== 1'b0) || (ack_error !== 1'b0) || (done !== 1'b0) ||
            (scl_oe !== 1'b0) || (sda_oe !== 1'b0) ||
            (scl_bus !== 1'b1) || (sda_bus !== 1'b1)) begin
            $display("[FAIL] TC1 Reset/Idle: busy=%b ack_err=%b done=%b scl_oe=%b sda_oe=%b",
                     busy, ack_error, done, scl_oe, sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] TC1: Reset Awal & Kondisi Idle");
        end

        // ------------------------------------------------------------
        // TC2: Single-Byte Write Normal (ACK)
        // ------------------------------------------------------------
        prev_start_cnt = slave_start_cnt;
        prev_stop_cnt  = slave_stop_cnt;
        launch_tx(TARGET_ADDR, 1'b0, 8'hA5);

        #1;
        if (busy !== 1'b1) begin
            $display("[FAIL] TC2: busy tidak naik saat transaksi Write dimulai");
            err_cnt = err_cnt + 1;
        end

        wait_for_done(tx_timeout);
        if (tx_timeout) begin
            $display("[FAIL] TC2: Timeout menunggu done");
            err_cnt = err_cnt + 1;
        end else begin
            if ((done !== 1'b1) || (busy !== 1'b0) || (ack_error !== 1'b0) ||
                (slave_rx_byte !== 8'hA5) || (slave_addr_matched !== 1'b1)) begin
                $display("[FAIL] TC2 Write Normal: done=%b busy=%b ack_err=%b slv_rx=0x%02h",
                         done, busy, ack_error, slave_rx_byte);
                err_cnt = err_cnt + 1;
            end else begin
                @(posedge clk_sys);
                #1;
                if ((done !== 1'b0) || (slave_start_cnt !== prev_start_cnt + 8'd1) ||
                    (slave_stop_cnt !== prev_stop_cnt + 8'd1)) begin
                    $display("[FAIL] TC2 Post-Done: done=%b start_cnt=%0d stop_cnt=%0d",
                             done, slave_start_cnt, slave_stop_cnt);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] TC2: Single-Byte Write Normal (0xA5 -> Slave 0x50)");
                end
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC3: Single-Byte Read Normal (ACK -> Data -> Master NACK)
        // ------------------------------------------------------------
        slave_tx_byte = 8'h3C;
        launch_tx(TARGET_ADDR, 1'b1, 8'h00);
        wait_for_done(tx_timeout);

        if (tx_timeout) begin
            $display("[FAIL] TC3: Timeout menunggu done");
            err_cnt = err_cnt + 1;
        end else begin
            if ((done !== 1'b1) || (busy !== 1'b0) || (ack_error !== 1'b0) ||
                (rx_data !== 8'h3C) || (slave_master_nack !== 1'b1)) begin
                $display("[FAIL] TC3 Read Normal: rx_data=0x%02h ack_err=%b m_nack=%b",
                         rx_data, ack_error, slave_master_nack);
                err_cnt = err_cnt + 1;
            end else begin
                // Verifikasi rx_data tetap ditahan di ST_IDLE dan done kembali 0
                repeat (5) @(posedge clk_sys);
                #1;
                if ((done !== 1'b0) || (rx_data !== 8'h3C)) begin
                    $display("[FAIL] TC3 Hold Idle: done=%b rx_data=0x%02h", done, rx_data);
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] TC3: Single-Byte Read Normal (Slave 0x50 -> rx_data=0x3C, Master NACK)");
                end
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC4: Address NACK (Alamat Tidak Cocok)
        // ------------------------------------------------------------
        launch_tx(WRONG_ADDR, 1'b0, 8'h99);
        wait_for_done(tx_timeout);

        if (tx_timeout) begin
            $display("[FAIL] TC4: Timeout menunggu done");
            err_cnt = err_cnt + 1;
        end else begin
            if ((ack_error !== 1'b1) || (busy !== 1'b0) || (slave_rx_byte !== 8'hA5)) begin
                $display("[FAIL] TC4 Address NACK: ack_err=%b busy=%b slv_rx=0x%02h",
                         ack_error, busy, slave_rx_byte);
                err_cnt = err_cnt + 1;
            end else begin
                repeat (5) @(posedge clk_sys);
                #1;
                if (ack_error !== 1'b1) begin
                    $display("[FAIL] TC4: ack_error tidak dipertahankan saat ST_IDLE");
                    err_cnt = err_cnt + 1;
                end else begin
                    $display("[PASS] TC4: Address NACK (Addr 0x3A -> ack_error=1, STOP)");
                end
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC5: Data NACK saat Write
        // ------------------------------------------------------------
        force_data_nack = 1'b1;
        launch_tx(TARGET_ADDR, 1'b0, 8'h5A);
        wait_for_done(tx_timeout);
        force_data_nack = 1'b0;

        if (tx_timeout) begin
            $display("[FAIL] TC5: Timeout menunggu done");
            err_cnt = err_cnt + 1;
        end else begin
            if ((ack_error !== 1'b1) || (slave_addr_matched !== 1'b1) || (slave_rx_byte !== 8'hA5)) begin
                $display("[FAIL] TC5 Data NACK: ack_err=%b addr_match=%b slv_rx=0x%02h",
                         ack_error, slave_addr_matched, slave_rx_byte);
                err_cnt = err_cnt + 1;
            end else begin
                $display("[PASS] TC5: Data NACK saat Write (Addr ACK, Data NACK -> ack_error=1)");
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC6: Isolasi Input Latch & Penolakan Trigger Saat Sibuk
        //      (Sekaligus menguji auto-clear ack_error dari TC5)
        // ------------------------------------------------------------
        launch_tx(TARGET_ADDR, 1'b0, 8'hC3);

        // Cek ack_error langsung bersih saat ST_START
        #1;
        if ((busy !== 1'b1) || (ack_error !== 1'b0)) begin
            $display("[FAIL] TC6 Auto-Clear: busy=%b ack_err=%b", busy, ack_error);
            err_cnt = err_cnt + 1;
        end

        // Ubah seluruh input host dan picu ulang start di tengah transaksi
        @(negedge clk_sys);
        addr    = 7'h12;
        rw      = 1'b1;
        tx_data = 8'hFF;

        repeat (120) @(posedge clk_sys);
        @(negedge clk_sys);
        start = 1'b1;
        @(negedge clk_sys);
        start = 1'b0;

        wait_for_done(tx_timeout);
        if (tx_timeout) begin
            $display("[FAIL] TC6: Timeout menunggu done");
            err_cnt = err_cnt + 1;
        end else begin
            if ((ack_error !== 1'b0) || (slave_rx_byte !== 8'hC3)) begin
                $display("[FAIL] TC6 Input Isolation: ack_err=%b slv_rx=0x%02h (expected 0xC3)",
                         ack_error, slave_rx_byte);
                err_cnt = err_cnt + 1;
            end else begin
                $display("[PASS] TC6: Isolasi Input Latch, Auto-Clear ack_error & Trigger Ditolak Saat Busy");
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC7: Bus Contention (sda_in == 0 saat Idle)
        // ------------------------------------------------------------
        @(negedge clk_sys);
        ext_sda_hold_low = 1'b1;
        // Tunggu 4 siklus agar sda_sync_1 (2-FF) terbaca LOW
        repeat (4) @(posedge clk_sys);

        launch_tx(TARGET_ADDR, 1'b0, 8'h7E);
        repeat (10) @(posedge clk_sys);
        #1;

        if ((busy !== 1'b0) || (scl_oe !== 1'b0) || (sda_oe !== 1'b0)) begin
            $display("[FAIL] TC7 Bus Contention: Master tetap jalan saat SDA LOW (busy=%b scl_oe=%b sda_oe=%b)",
                     busy, scl_oe, sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            // Lepas gangguan bus, tunggu 2-FF sync kembali HIGH, lalu kirim transaksi
            @(negedge clk_sys);
            ext_sda_hold_low = 1'b0;
            repeat (5) @(posedge clk_sys);

            launch_tx(TARGET_ADDR, 1'b0, 8'h7E);
            wait_for_done(tx_timeout);
            if (tx_timeout || (ack_error !== 1'b0) || (slave_rx_byte !== 8'h7E)) begin
                $display("[FAIL] TC7 Recovery: timeout=%b ack_err=%b slv_rx=0x%02h",
                         tx_timeout, ack_error, slave_rx_byte);
                err_cnt = err_cnt + 1;
            end else begin
                $display("[PASS] TC7: Bus Contention Ditahan & Transaksi Pulih Setelah Bus Bebas (0x7E)");
            end
        end

        repeat (10) @(posedge clk_sys);

        // ------------------------------------------------------------
        // TC8: Reset Sinkron di Tengah Transaksi
        // ------------------------------------------------------------
        launch_tx(TARGET_ADDR, 1'b0, 8'h55);
        repeat (450) @(posedge clk_sys); // Pertengahan ST_ADDR

        @(negedge clk_sys);
        rst = 1'b1;
        repeat (2) @(posedge clk_sys);
        @(negedge clk_sys);
        rst = 1'b0;
        repeat (3) @(posedge clk_sys);
        #1;

        if ((busy !== 1'b0) || (ack_error !== 1'b0) || (done !== 1'b0) ||
            (scl_oe !== 1'b0) || (sda_oe !== 1'b0) ||
            (scl_bus !== 1'b1) || (sda_bus !== 1'b1)) begin
            $display("[FAIL] TC8 Mid-Tx Reset: busy=%b ack_err=%b done=%b scl_oe=%b sda_oe=%b",
                     busy, ack_error, done, scl_oe, sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] TC8: Reset Sinkron di Tengah Transaksi");
        end

        // ------------------------------------------------------------
        // Ringkasan Akhir
        // ------------------------------------------------------------
        $display("============================================================");
        if (err_cnt == 0) begin
            $display("  ALL 8 SYSTEM TEST CASES PASSED (0 ERRORS)");
        end else begin
            $display("  VERIFICATION FAILED WITH %0d ERROR(S)", err_cnt);
        end
        $display("============================================================");
        $finish;
    end

endmodule