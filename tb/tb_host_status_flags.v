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

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_host_status_flags.vcd");
        $dumpvars(0, tb_host_status_flags);
        $monitor("t=%0t ns | rst=%b state=%0d bit_done=%b sda_smp=%b | busy=%b ack_error=%b done=%b",
                 $time, rst, state, bit_done, sda_sample, busy, ack_error, done);
    end

    // Skenario stimulus pengujian (sinkron pada rising edge clk_sys)
    initial begin
        // 1. Fase Reset Awal (t = 0..150 ns) -> Ekspektasi busy = 0, ack_error = 0, done = 0
        rst        = 1'b1;
        state      = ST_IDLE;
        bit_done   = 1'b0;
        sda_sample = 1'b1;
        @(posedge clk_sys); // t = 50 ns: reset menginisialisasi ack_error <= 0, done <= 0
        @(posedge clk_sys); // t = 150 ns: lepas reset
        rst <= 1'b0;

        // 2. Idle pasca-reset (t = 150..250 ns)
        @(posedge clk_sys); // t = 250 ns: mulai Transaksi 1 (masuk ST_START)
        state <= ST_START;

        // 3. Transaksi 1: Sukses ACK + uji negatif ST_ADDR & ST_STOP (t = 250..1150 ns)
        @(posedge clk_sys); // t = 350 ns: masuk ST_ADDR (bit_done = 0 dulu)
        state      <= ST_ADDR;
        bit_done   <= 1'b0;
        sda_sample <= 1'b1;

        @(posedge clk_sys); // t = 450 ns: akhir bit ST_ADDR (bit_done = 1, sda_sample = 1)
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 550 ns: ST_ADDR diabaikan, masuk ST_ADDR_ACK (ACK = 0, bit_done = 0)
        state      <= ST_ADDR_ACK;
        bit_done   <= 1'b0;
        sda_sample <= 1'b0;

        @(posedge clk_sys); // t = 650 ns: akhir bit ST_ADDR_ACK (bit_done = 1, ACK = 0)
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 750 ns: ACK valid, masuk ST_STOP (bit_done = 0)
        state    <= ST_STOP;
        bit_done <= 1'b0;

        @(posedge clk_sys); // t = 850 ns: akhir bit ST_STOP (bit_done = 1)
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 950 ns: done naik ke 1 bersamaan masuk ST_IDLE (busy = 0)
        state    <= ST_IDLE;
        bit_done <= 1'b0;

        @(posedge clk_sys); // t = 1050 ns: done otomatis turun ke 0 (pulsa 1 siklus)
        @(posedge clk_sys); // t = 1150 ns: mulai Transaksi 2 (masuk ST_START)
        state <= ST_START;

        // 4. Transaksi 2: NACK di ST_ADDR_ACK & ack_error sticky (t = 1150..1850 ns)
        @(posedge clk_sys); // t = 1250 ns: masuk ST_ADDR_ACK dengan NACK (1), bit_done = 0
        state      <= ST_ADDR_ACK;
        bit_done   <= 1'b0;
        sda_sample <= 1'b1;

        @(posedge clk_sys); // t = 1350 ns: akhir bit ST_ADDR_ACK (bit_done = 1)
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 1450 ns: NACK terkunci -> ack_error naik ke 1, masuk ST_STOP
        state      <= ST_STOP;
        bit_done   <= 1'b0;
        sda_sample <= 1'b0;

        @(posedge clk_sys); // t = 1550 ns: akhir bit ST_STOP (bit_done = 1), ack_error bertahan 1
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 1650 ns: done naik ke 1 bersamaan ST_IDLE (busy = 0), ack_error sticky 1
        state    <= ST_IDLE;
        bit_done <= 1'b0;

        @(posedge clk_sys); // t = 1750 ns: done turun ke 0, ack_error tetap 1
        @(posedge clk_sys); // t = 1850 ns: mulai Transaksi 3 (masuk ST_START)
        state <= ST_START;

        // 5. Transaksi 3: Auto-clear ST_START (2 siklus), NACK ST_WRITE_ACK (2 siklus), & prioritas reset
        @(posedge clk_sys); // t = 1950 ns: ack_error bersih 1 -> 0 saat masih di ST_START
        @(posedge clk_sys); // t = 2050 ns: masuk ST_WRITE_ACK dengan NACK (1), bit_done = 0
        state      <= ST_WRITE_ACK;
        bit_done   <= 1'b0;
        sda_sample <= 1'b1;

        @(posedge clk_sys); // t = 2150 ns: akhir bit ST_WRITE_ACK (bit_done = 1)
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 2250 ns: NACK di ST_WRITE_ACK -> ack_error naik ke 1, masuk ST_STOP
        state      <= ST_STOP;
        bit_done   <= 1'b0;
        sda_sample <= 1'b0;

        @(posedge clk_sys); // t = 2350 ns: aktifkan rst = 1 bersamaan akhir ST_STOP (bit_done = 1)
        rst      <= 1'b1;
        bit_done <= 1'b1;

        @(posedge clk_sys); // t = 2450 ns: prioritas reset -> ack_error -> 0, done ditahan 0; sinyal hulu tereset
        state      <= ST_IDLE;
        bit_done   <= 1'b0;
        sda_sample <= 1'b1;

        @(posedge clk_sys); // t = 2550 ns: akhir simulasi

        $finish;
    end

endmodule