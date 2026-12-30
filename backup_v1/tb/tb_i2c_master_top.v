`timescale 1ns / 1ps

module tb_i2c_master_top;

    // 1. Sinyal Port Input DUT (Host -> Master)
    reg        clk_sys;
    reg        rst;
    reg        start;
    reg  [6:0] addr;
    reg        rw;
    reg  [7:0] tx_data;
    wire       sda_in;

    // 2. Sinyal Port Output DUT (Master -> Host & Bus)
    wire [7:0] rx_data;
    wire       busy;
    wire       ack_error;
    wire       done;
    wire       scl_oe;
    wire       sda_oe;

    // 3. Sinyal Tiruan Bus Open-Drain & Respon Slave
    reg        slave_sda_oe;
    wire       scl_bus;
    wire       sda_bus;

    // 4. Register Bantu untuk Mengecek Data di Bus
    reg  [7:0] cek_addr;
    reg  [7:0] cek_data;
    reg  [7:0] slave_data;
    integer    i;

    // Pemodelan Bus Fisik Open-Drain dengan Pull-Up
    assign scl_bus = scl_oe ? 1'b0 : 1'b1;
    assign sda_bus = (sda_oe || slave_sda_oe) ? 1'b0 : 1'b1;
    assign sda_in  = sda_bus;

    // Instansiasi Top-Level I2C Master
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

    // Clock Sistem 10 MHz (Periode 100 ns)
    initial clk_sys = 1'b0;
    always #50 clk_sys = ~clk_sys;

    initial begin
        // Kondisi Awal & Reset
        rst          = 1'b1;
        start        = 1'b0;
        addr         = 7'h00;
        rw           = 1'b0;
        tx_data      = 8'h00;
        slave_sda_oe = 1'b0;
        cek_addr     = 8'h00;
        cek_data     = 8'h00;
        slave_data   = 8'h3C;

        repeat (5) @(posedge clk_sys);
        @(negedge clk_sys);
        rst = 1'b0;
        repeat (5) @(posedge clk_sys);

        // ============================================================
        // TC1: WRITE NORMAL (Alamat 0x50, RW=0, Data 0xA5)
        // ============================================================
        @(negedge clk_sys);
        addr    = 7'h50;
        rw      = 1'b0;
        tx_data = 8'hA5;
        start   = 1'b1;
        @(negedge clk_sys);
        start   = 1'b0;

        // Baca 8 bit frame alamat + RW saat SCL naik
        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge scl_bus);
            cek_addr[i] = sda_bus;
        end

        // Slave kirim ACK alamat (tarik SDA=0 selama 1 pulsa SCL)
        @(negedge scl_bus);
        slave_sda_oe = 1'b1;
        @(posedge scl_bus);
        @(negedge scl_bus);
        slave_sda_oe = 1'b0;

        // Baca 8 bit data Write saat SCL naik
        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge scl_bus);
            cek_data[i] = sda_bus;
        end

        // Slave kirim ACK data
        @(negedge scl_bus);
        slave_sda_oe = 1'b1;
        @(posedge scl_bus);
        @(negedge scl_bus);
        slave_sda_oe = 1'b0;

        // Tunggu kondisi STOP selesai (strobe done)
        @(posedge done);
        #1;
        if ((cek_addr == 8'hA0) && (cek_data == 8'hA5) && (ack_error == 1'b0))
            $display("[PASS] TC1 Write Normal: addr_frame=0x%02h data=0x%02h ack_error=%b",
                     cek_addr, cek_data, ack_error);
        else
            $display("[FAIL] TC1 Write Normal: addr_frame=0x%02h data=0x%02h ack_error=%b",
                     cek_addr, cek_data, ack_error);

        repeat (10) @(posedge clk_sys);

        // ============================================================
        // TC2: READ NORMAL (Alamat 0x50, RW=1, Slave kirim 0x3C)
        // ============================================================
        @(negedge clk_sys);
        addr    = 7'h50;
        rw      = 1'b1;
        tx_data = 8'h00;
        start   = 1'b1;
        @(negedge clk_sys);
        start   = 1'b0;

        // Baca 8 bit frame alamat + RW
        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge scl_bus);
            cek_addr[i] = sda_bus;
        end

        // Slave kirim ACK alamat
        @(negedge scl_bus);
        slave_sda_oe = 1'b1;
        @(posedge scl_bus);

        // Slave kirim 8 bit data (0x3C) satu per satu saat SCL rendah
        for (i = 7; i >= 0; i = i - 1) begin
            @(negedge scl_bus);
            slave_sda_oe = ~slave_data[i];
            @(posedge scl_bus);
        end

        // Lepas SDA agar Master mengirim NACK penutup lalu STOP
        @(negedge scl_bus);
        slave_sda_oe = 1'b0;

        @(posedge done);
        #1;
        if ((cek_addr == 8'hA1) && (rx_data == 8'h3C) && (ack_error == 1'b0))
            $display("[PASS] TC2 Read Normal: addr_frame=0x%02h rx_data=0x%02h ack_error=%b",
                     cek_addr, rx_data, ack_error);
        else
            $display("[FAIL] TC2 Read Normal: addr_frame=0x%02h rx_data=0x%02h ack_error=%b",
                     cek_addr, rx_data, ack_error);

        repeat (10) @(posedge clk_sys);

        // ============================================================
        // TC3: ADDRESS NACK (Alamat 0x3A, Slave tidak menarik SDA)
        // ============================================================
        @(negedge clk_sys);
        addr    = 7'h3A;
        rw      = 1'b0;
        tx_data = 8'h99;
        start   = 1'b1;
        @(negedge clk_sys);
        start   = 1'b0;

        // slave_sda_oe dibiarkan 0 (NACK), langsung tunggu STOP & done
        @(posedge done);
        #1;
        if (ack_error == 1'b1)
            $display("[PASS] TC3 Address NACK: ack_error=%b (Master langsung STOP)", ack_error);
        else
            $display("[FAIL] TC3 Address NACK: ack_error=%b (seharusnya 1)", ack_error);

        repeat (10) @(posedge clk_sys);

        // ============================================================
        // TC4: RESET DI TENGAH TRANSAKSI
        // ============================================================
        @(negedge clk_sys);
        addr    = 7'h50;
        rw      = 1'b0;
        tx_data = 8'h55;
        start   = 1'b1;
        @(negedge clk_sys);
        start   = 1'b0;

        // Tunggu 3 pulsa SCL berjalan lalu aktifkan reset
        repeat (3) @(posedge scl_bus);
        @(negedge clk_sys);
        rst = 1'b1;
        repeat (2) @(posedge clk_sys);
        @(negedge clk_sys);
        rst = 1'b0;
        repeat (2) @(posedge clk_sys);
        #1;

        if ((busy == 1'b0) && (scl_bus == 1'b1) && (sda_bus == 1'b1))
            $display("[PASS] TC4 Mid-Transaction Reset: busy=%b scl_bus=%b sda_bus=%b",
                     busy, scl_bus, sda_bus);
        else
            $display("[FAIL] TC4 Mid-Transaction Reset: busy=%b scl_bus=%b sda_bus=%b",
                     busy, scl_bus, sda_bus);

        $display("SIMULASI TOP-LEVEL SELESAI.");
        $finish;
    end

endmodule