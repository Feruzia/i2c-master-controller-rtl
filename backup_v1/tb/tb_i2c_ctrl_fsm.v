`timescale 1ns / 1ps

module tb_i2c_ctrl_fsm;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg        start_pulse;
    reg        sda_sync_1;
    reg        rw_reg;
    reg        bit_done;
    reg        byte_done;
    reg        sda_sample;

    // Jalur pemantau keluaran dari DUT
    wire [3:0] state;

    // Instansiasi Unit Under Test (DUT)
    i2c_ctrl_fsm uut (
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

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan transisi state
    initial begin
        $timeformat(-9,0,"",6);
        $dumpfile("tb_i2c_ctrl_fsm.vcd");
        $dumpvars(0, tb_i2c_ctrl_fsm);
        $monitor("t=%0t ns | rst=%b | state=%0d | start_p=%b sda_s1=%b rw=%b bit_d=%b byte_d=%b sda_smp=%b",
                 $time, rst, state, start_pulse, sda_sync_1, rw_reg, bit_done, byte_done, sda_sample);
    end

    // Task bantu untuk membangkitkan strobe 1 siklus clock
    task pulse_bit_done;
        begin
            bit_done = 1'b1;
            #100;
            bit_done = 1'b0;
            #100;
        end
    endtask

    task pulse_byte_done;
        begin
            byte_done = 1'b1;
            #100;
            byte_done = 1'b0;
            #100;
        end
    endtask

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal
        rst         = 1'b1;
        start_pulse = 1'b0;
        sda_sync_1  = 1'b1;
        rw_reg      = 1'b0;
        bit_done    = 1'b0;
        byte_done   = 1'b0;
        sda_sample  = 1'b0;
        #200;

        rst = 1'b0;
        #100;

        // 2. Uji start saat bus sibuk (sda_sync_1 = 0) -> harus tetap ST_IDLE (0)
        sda_sync_1  = 1'b0;
        start_pulse = 1'b1;
        #100;
        start_pulse = 1'b0;
        #100;

        // =====================================================================
        // 3. SKENARIO A: Transaksi WRITE Lengkap (rw_reg = 0, ACK diterima)
        // =====================================================================
        sda_sync_1  = 1'b1;
        rw_reg      = 1'b0;
        start_pulse = 1'b1; // -> masuk ST_START (1)
        #100;
        start_pulse = 1'b0;
        #100;

        pulse_bit_done();   // ST_START (1) -> ST_ADDR (2)
        pulse_byte_done();  // ST_ADDR (2) -> ST_ADDR_ACK (3)

        sda_sample = 1'b0;  // Slave kirim ACK (0)
        pulse_bit_done();   // ST_ADDR_ACK (3) -> ST_WRITE (4)

        pulse_byte_done();  // ST_WRITE (4) -> ST_WRITE_ACK (5)

        sda_sample = 1'b0;  // Slave kirim ACK (0) setelah data byte
        pulse_bit_done();   // ST_WRITE_ACK (5) -> ST_STOP (8)

        pulse_bit_done();   // ST_STOP (8) -> ST_IDLE (0)
        #100;

        // =====================================================================
        // 4. SKENARIO B: Transaksi READ Lengkap (rw_reg = 1, ACK diterima)
        // =====================================================================
        rw_reg      = 1'b1;
        start_pulse = 1'b1; // -> masuk ST_START (1)
        #100;
        start_pulse = 1'b0;
        #100;

        pulse_bit_done();   // ST_START (1) -> ST_ADDR (2)
        pulse_byte_done();  // ST_ADDR (2) -> ST_ADDR_ACK (3)

        sda_sample = 1'b0;  // Slave kirim ACK (0)
        pulse_bit_done();   // ST_ADDR_ACK (3) -> ST_READ (6)

        pulse_byte_done();  // ST_READ (6) -> ST_READ_NACK (7)
        pulse_bit_done();   // ST_READ_NACK (7) -> ST_STOP (8)
        pulse_bit_done();   // ST_STOP (8) -> ST_IDLE (0)
        #100;

        // =====================================================================
        // 5. SKENARIO C: Address NACK (sda_sample = 1 saat ST_ADDR_ACK)
        // =====================================================================
        rw_reg      = 1'b0;
        start_pulse = 1'b1; // -> masuk ST_START (1)
        #100;
        start_pulse = 1'b0;
        #100;

        pulse_bit_done();   // ST_START (1) -> ST_ADDR (2)
        pulse_byte_done();  // ST_ADDR (2) -> ST_ADDR_ACK (3)

        sda_sample = 1'b1;  // Slave tidak merespons -> NACK (1)
        pulse_bit_done();   // ST_ADDR_ACK (3) -> langsung ST_STOP (8)

        pulse_bit_done();   // ST_STOP (8) -> ST_IDLE (0)
        #100;

        $finish;
    end

endmodule