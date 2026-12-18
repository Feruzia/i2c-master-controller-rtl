`timescale 1ns / 1ps

module tb_bit_byte_cnt;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE     = 4'd0;
    localparam [3:0] ST_START    = 4'd1;
    localparam [3:0] ST_ADDR     = 4'd2;
    localparam [3:0] ST_ADDR_ACK = 4'd3;
    localparam [3:0] ST_WRITE    = 4'd4;
    localparam [3:0] ST_READ     = 4'd6;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg        bit_done;

    // Jalur pemantau keluaran dari DUT
    wire [2:0] bit_cnt;
    wire       byte_done;

    // Instansiasi Unit Under Test (DUT)
    bit_byte_cnt uut (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .state     (state),
        .bit_done  (bit_done),
        .bit_cnt   (bit_cnt),
        .byte_done (byte_done)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_bit_byte_cnt.vcd");
        $dumpvars(0, tb_bit_byte_cnt);
        $monitor("t=%0t ns | rst=%b state=%0d bit_done=%b | bit_cnt=%0d | byte_done=%b",
                 $time, rst, state, bit_done, bit_cnt, byte_done);
    end

    // Skenario stimulus pengujian (sinkron pada rising edge clk_sys meniru output register Modul 4 & 5)
    integer i;
    initial begin
        // 1. Fase Reset Awal (t = 0..150 ns) -> Ekspektasi bit_cnt = 7, byte_done = 0
        rst      = 1'b1;
        state    = ST_IDLE;
        bit_done = 1'b0;
        @(posedge clk_sys); // t = 50 ns: reset mengeksekusi bit_cnt <= 7
        @(posedge clk_sys); // t = 150 ns: lepas reset
        rst <= 1'b0;

        // 2. Lepas reset di ST_IDLE (t = 150..250 ns) -> Ekspektasi bit_cnt = 7, byte_done = 0
        @(posedge clk_sys); // t = 250 ns: masuk ST_START dengan bit_done = 1
        state    <= ST_START;
        bit_done <= 1'b1;

        // 3. State non-transfer ST_START dengan bit_done = 1 (t = 250..450 ns)
        // Ekspektasi: bit_cnt tetap 7, byte_done tetap 0
        @(posedge clk_sys); // t = 350 ns: bit_done diabaikan di ST_START
        bit_done <= 1'b0;
        @(posedge clk_sys); // t = 450 ns: masuk ST_ADDR
        state <= ST_ADDR;

        // 4. ST_ADDR: 8 pulsa bit_done berturut-turut (t = 450..2050 ns)
        // Ekspektasi: bit_cnt turun 7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1 -> 0;
        //             byte_done = 1 hanya aktif 1 kali pada t = 1950..2050 ns (saat bit_cnt = 0)
        for (i = 0; i < 8; i = i + 1) begin
            @(posedge clk_sys);
            bit_done <= 1'b1;
            @(posedge clk_sys);
            bit_done <= 1'b0;
        end

        // 5. Transisi ke ST_ADDR_ACK (t = 2050..2350 ns) -> Ekspektasi bit_cnt muat ulang 0 -> 7
        @(posedge clk_sys); // t = 2150 ns: masuk ST_ADDR_ACK
        state <= ST_ADDR_ACK;
        @(posedge clk_sys); // t = 2250 ns: bit_cnt muat ulang 0 -> 7
        @(posedge clk_sys); // t = 2350 ns: masuk ST_WRITE
        state <= ST_WRITE;

        // 6. ST_WRITE: 2 pulsa bit_done lalu keluar ke ST_IDLE (t = 2350..2950 ns)
        // Ekspektasi: bit_cnt turun 7 -> 6 -> 5, lalu muat ulang ke 7 di ST_IDLE
        @(posedge clk_sys); // t = 2450 ns
        bit_done <= 1'b1;
        @(posedge clk_sys); // t = 2550 ns: bit_cnt -> 6
        bit_done <= 1'b0;
        @(posedge clk_sys); // t = 2650 ns
        bit_done <= 1'b1;
        @(posedge clk_sys); // t = 2750 ns: bit_cnt -> 5
        bit_done <= 1'b0;
        @(posedge clk_sys); // t = 2850 ns: masuk ST_IDLE
        state <= ST_IDLE;
        @(posedge clk_sys); // t = 2950 ns: bit_cnt muat ulang 5 -> 7, lalu masuk ST_READ
        state <= ST_READ;

        // 7. ST_READ: 1 pulsa bit_done lalu uji prioritas rst bersamaan bit_done = 1 (t = 2950..3450 ns)
        // Ekspektasi: bit_cnt turun 7 -> 6, lalu rst = 1 mengembalikan bit_cnt ke 7
        @(posedge clk_sys); // t = 3050 ns
        bit_done <= 1'b1;
        @(posedge clk_sys); // t = 3150 ns: bit_cnt -> 6
        bit_done <= 1'b0;
        @(posedge clk_sys); // t = 3250 ns: aktifkan rst dan bit_done bersamaan
        rst      <= 1'b1;
        bit_done <= 1'b1;
        @(posedge clk_sys); // t = 3350 ns: prioritas reset -> bit_cnt kembali ke 7
        bit_done <= 1'b0;
        @(posedge clk_sys); // t = 3450 ns: akhir simulasi

        $finish;
    end

endmodule