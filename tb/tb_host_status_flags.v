`timescale 1ns / 1ps

module tb_host_status_flags;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_STOP      = 4'd8;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg        bit_done;
    reg        sda_sample;

    // Jalur pemantau keluaran dari DUT
    wire       busy;
    wire       ack_error;
    wire       done;

    // Instansiasi Unit Under Test (DUT)
    host_status_flags uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .bit_done   (bit_done),
        .sda_sample (sda_sample),
        .busy       (busy),
        .ack_error  (ack_error),
        .done       (done)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_host_status_flags.vcd");
        $dumpvars(0, tb_host_status_flags);
        $monitor("t=%0t ns | rst=%b state=%0d bit_done=%b sda_smp=%b | busy=%b ack_error=%b done=%b",
                 $time, rst, state, bit_done, sda_sample, busy, ack_error, done);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal
        rst        = 1'b1;
        state      = ST_IDLE;
        bit_done   = 1'b0;
        sda_sample = 1'b0;
        #200;

        rst = 1'b0;
        #100;

        // 2. Transaksi 1: Sukses dengan ACK (sda_sample = 0)
        state = ST_START; // busy langsung naik ke 1
        #100;

        state      = ST_ADDR_ACK;
        sda_sample = 1'b0; // ACK
        bit_done   = 1'b1;
        #100;
        bit_done   = 1'b0;
        #100;

        // Selesai di ST_STOP -> done harus aktif 1 siklus clock saat bit_done = 1
        state    = ST_STOP;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        state    = ST_IDLE; // busy turun ke 0, done otomatis turun ke 0
        #200;

        // 3. Transaksi 2: Terjadi NACK di ST_WRITE_ACK (sda_sample = 1)
        state = ST_START;
        #100;

        state      = ST_WRITE_ACK;
        sda_sample = 1'b1; // NACK!
        bit_done   = 1'b1;
        #100; // Rising edge t=1050 ns -> ack_error naik ke 1
        bit_done   = 1'b0;
        #100;

        state    = ST_STOP;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        state    = ST_IDLE; // ack_error harus tetap bertahan (sticky = 1) di ST_IDLE
        #200;

        // 4. Transaksi 3 dimulai (ST_START) -> ack_error harus otomatis dibersihkan ke 0
        state = ST_START;
        #200;

        $finish;
    end

endmodule