`timescale 1ns / 1ps

module tb_trigger_edge_detector;

    // Sinyal stimulus ke DUT
    reg  clk_sys;
    reg  rst;
    reg  start;

    // Jalur pemantau keluaran dari DUT
    wire start_pulse;

    // Instansiasi Unit Under Test (DUT)
    trigger_edge_detector uut (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .start       (start),
        .start_pulse (start_pulse)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_trigger_edge_detector.vcd");
        $dumpvars(0, tb_trigger_edge_detector);
        $monitor("t=%0t ns | rst=%b | start=%b | start_d=%b | start_pulse=%b",
                 $time, rst, start, uut.start_d, start_pulse);
    end

    // Skenario stimulus pengujian (seluruh perubahan sinyal tepat pada falling edge clk_sys)
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        rst   = 1'b1;
        start = 1'b0;
        #200;

        // 2. Lepas reset, kondisi idle (t = 200 ns s.d. 300 ns)
        rst = 1'b0;
        #100;

        // 3. Pemicu start ditahan HIGH selama 4 siklus clock (t = 300 ns s.d. 700 ns)
        // Ekspektasi: start_pulse HIGH pada t=300..350 ns, lalu LOW setelah rising edge t=350 ns
        start = 1'b1;
        #400;

        // 4. Turunkan sinyal start ke LOW (t = 700 ns s.d. 900 ns)
        start = 1'b0;
        #200;

        // 5. Pemicu kedua singkat selama 1 siklus clock (t = 900 ns s.d. 1200 ns)
        start = 1'b1;
        #100;
        start = 1'b0;
        #200;

        // 6. Uji reset sinkron saat sinyal start masih HIGH (t = 1200 ns s.d. 1500 ns)
        // start naik pada t = 1200 ns, rst naik tepat pada falling edge t = 1300 ns
        start = 1'b1;
        #100;
        rst = 1'b1;
        #200;

        $finish;
    end

endmodule