`timescale 1ns / 1ps

module tb_baud_quarter_cnt;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE  = 4'd0;
    localparam [3:0] ST_START = 4'd1;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;

    // Jalur pemantau keluaran dari DUT
    wire [4:0] clk_cnt;
    wire [1:0] q_step;
    wire       bit_done;

    // Instansiasi Unit Under Test (DUT)
    baud_quarter_cnt uut (
        .clk_sys  (clk_sys),
        .rst      (rst),
        .state    (state),
        .clk_cnt  (clk_cnt),
        .q_step   (q_step),
        .bit_done (bit_done)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan transisi kuartal & bit_done
    initial begin
        $timeformat(-9,0,"",6);
        $dumpfile("tb_baud_quarter_cnt.vcd");
        $dumpvars(0, tb_baud_quarter_cnt);
        $monitor("t=%0t ns | rst=%b | state=%0d | timer_en=%b | q_step=%0d | clk_cnt=%0d | bit_done=%b",
                 $time, rst, state, uut.timer_en, q_step, clk_cnt, bit_done);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        rst   = 1'b1;
        state = ST_IDLE;
        #200;

        // 2. Lepas reset saat masih di ST_IDLE (t = 200 ns s.d. 400 ns)
        // Ekspektasi: timer_en = 0, counter tetap 0
        rst = 1'b0;
        #200;

        // 3. Masuk state aktif (ST_START) selama 1,25 periode bit penuh (125 siklus = 12.500 ns)
        // Ekspektasi: q_step berganti tiap 2.500 ns, bit_done aktif pada akhir kuartal 3 (t = 10.300..10.350 ns)
        state = ST_START;
        #12500;

        // 4. Kembali ke ST_IDLE di tengah hitungan (t = 12.900 ns s.d. 13.200 ns)
        // Ekspektasi: timer_en = 0, clk_cnt dan q_step langsung kembali ke 0
        state = ST_IDLE;
        #300;

        $finish;
    end

endmodule