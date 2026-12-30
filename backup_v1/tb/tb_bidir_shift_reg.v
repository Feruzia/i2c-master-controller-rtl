`timescale 1ns / 1ps

module tb_bidir_shift_reg;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE  = 4'd0;
    localparam [3:0] ST_ADDR  = 4'd2;
    localparam [3:0] ST_WRITE = 4'd4;
    localparam [3:0] ST_READ  = 4'd6;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg  [1:0] q_step;
    reg  [4:0] clk_cnt;
    reg  [2:0] bit_cnt;
    reg        bit_done;
    reg  [7:0] frame_mux;
    reg        sda_sample;

    // Jalur pemantau keluaran dari DUT
    wire [7:0] shift_reg;

    // Instansiasi Unit Under Test (DUT)
    bidir_shift_reg uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .q_step     (q_step),
        .clk_cnt    (clk_cnt),
        .bit_cnt    (bit_cnt),
        .bit_done   (bit_done),
        .frame_mux  (frame_mux),
        .sda_sample (sda_sample),
        .shift_reg  (shift_reg)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis (format biner)
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_bidir_shift_reg.vcd");
        $dumpvars(0, tb_bidir_shift_reg);
        $monitor("t=%0t ns | rst=%b state=%0d q=%0d cnt=%0d bit_cnt=%0d bit_done=%b sda_sample=%b | shift_reg=%08b (MSB=%b)",
                 $time, rst, state, q_step, clk_cnt, bit_cnt, bit_done, sda_sample, shift_reg, shift_reg[7]);
    end

    // Skenario stimulus pengujian (perubahan sinyal tepat pada falling edge clk_sys)
    initial begin
        // 1. Reset awal (t = 0..200 ns) -> Ekspektasi 00000000
        rst        = 1'b1;
        state      = ST_IDLE;
        q_step     = 2'd0;
        clk_cnt    = 5'd0;
        bit_cnt    = 3'd7;
        bit_done   = 1'b0;
        frame_mux  = 8'b1010_0101;
        sda_sample = 1'b0;
        #200;

        // 2. Lepas reset di ST_IDLE (t = 200..300 ns) -> Ekspektasi tetap 00000000
        rst = 1'b0;
        #100;

        // 3. ST_ADDR: Parallel Load (t = 300..400 ns) -> Ekspektasi 10100101
        state = ST_ADDR;
        #100;

        // 4. ST_ADDR: Uji negatif Parallel Load saat clk_cnt = 1 (t = 400..500 ns) -> Ekspektasi tetap 10100101
        clk_cnt   = 5'd1;
        frame_mux = 8'b1111_0000;
        #100;

        // 5. ST_ADDR: Shift-left batas atas (bit_cnt=7) & batas bawah aktif (bit_cnt=1) (t = 500..900 ns)
        // Ekspektasi: 10100101 -> 01001010 -> 10010100
        q_step   = 2'd3;
        clk_cnt  = 5'd24;
        bit_cnt  = 3'd7;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        bit_cnt  = 3'd1;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // 6. ST_ADDR: Batas akhir bit_cnt = 0 dengan bit_done = 1 (t = 900..1100 ns) -> Ekspektasi tetap 10010100
        bit_cnt  = 3'd0;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // 7. ST_WRITE: Parallel Load (t = 1100..1200 ns) -> Ekspektasi 00111100
        state     = ST_WRITE;
        q_step    = 2'd0;
        clk_cnt   = 5'd0;
        bit_cnt   = 3'd7;
        frame_mux = 8'b0011_1100;
        #100;

        // 8. ST_WRITE: Shift-left (bit_cnt=7) lalu batas akhir (bit_cnt=0) (t = 1200..1600 ns)
        // Ekspektasi: 00111100 -> 01111000, lalu tetap 01111000
        q_step   = 2'd3;
        clk_cnt  = 5'd24;
        bit_cnt  = 3'd7;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        bit_cnt  = 3'd0;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // 9. Reset sinkron di tengah operasi (t = 1600..1700 ns) -> Ekspektasi 00000000
        rst = 1'b1;
        #100;

        // 10. ST_READ: Uji negatif Parallel Load saat q=0, cnt=0, bit_cnt=7 (t = 1700..1800 ns) -> Ekspektasi tetap 00000000
        rst       = 1'b0;
        state     = ST_READ;
        q_step    = 2'd0;
        clk_cnt   = 5'd0;
        bit_cnt   = 3'd7;
        frame_mux = 8'b1111_1111;
        #100;

        // 11. ST_READ: Shift-left masuk pada bit_cnt=7 (sda_sample=1) & bit_cnt=1 (sda_sample=0) (t = 1800..2200 ns)
        // Ekspektasi: 00000000 -> 00000001 -> 00000010
        q_step     = 2'd3;
        clk_cnt    = 5'd24;
        bit_cnt    = 3'd7;
        sda_sample = 1'b1;
        bit_done   = 1'b1;
        #100;
        bit_done   = 1'b0;
        #100;

        bit_cnt    = 3'd1;
        sda_sample = 1'b0;
        bit_done   = 1'b1;
        #100;
        bit_done   = 1'b0;
        #100;

        // 12. ST_READ: Batas akhir bit_cnt = 0 dengan bit_done = 1 (t = 2200..2400 ns) -> Ekspektasi tetap 00000010
        bit_cnt    = 3'd0;
        sda_sample = 1'b1;
        bit_done   = 1'b1;
        #100;
        bit_done   = 1'b0;
        #100;

        // 13. ST_IDLE: Kondisi tahan di luar state aktif meski bit_done = 1 (t = 2400..2600 ns) -> Ekspektasi tetap 00000010
        state      = ST_IDLE;
        bit_cnt    = 3'd4;
        sda_sample = 1'b1;
        bit_done   = 1'b1;
        #100;
        bit_done   = 1'b0;
        #100;

        $finish;
    end

endmodule