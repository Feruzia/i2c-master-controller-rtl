`timescale 1ns / 1ps

module tb_input_sync_2ff;

    // Sinyal stimulus ke DUT
    reg  clk_sys;
    reg  rst;
    reg  sda_in;

    // Jalur pemantau keluaran dari DUT
    wire sda_sync_1;

    // Instansiasi Unit Under Test (DUT)
    input_sync_2ff uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sda_in     (sda_in),
        .sda_sync_1 (sda_sync_1)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, " ns", 6);
        $dumpfile("tb_input_sync_2ff.vcd");
        $dumpvars(0, tb_input_sync_2ff);
        $monitor("t=%0t | rst=%b | sda_in=%b | sda_sync_0=%b | sda_sync_1=%b",
                 $time, rst, sda_in, uut.sda_sync_0, sda_sync_1);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        // Ekspektasi: sda_sync_0 dan sda_sync_1 langsung bernilai 1 meskipun sda_in = 0
        rst    = 1'b1;
        sda_in = 1'b0;
        #200;

        // 2. Lepas reset saat sda_in = 1 (kondisi bus idle) (t = 200 ns s.d. 400 ns)
        sda_in = 1'b1;
        rst    = 1'b0;
        #200;

        // 3. Perubahan asinkron sda_in turun ke 0 pada t = 420 ns (bukan pada tepi clock)
        // Rising edge berikutnya terjadi pada t = 450 ns (tahap 1) dan t = 550 ns (tahap 2)
        #20;
        sda_in = 1'b0;
        #380;

        // 4. Perubahan asinkron sda_in naik ke 1 pada t = 830 ns
        // Rising edge berikutnya terjadi pada t = 850 ns (tahap 1) dan t = 950 ns (tahap 2)
        #30;
        sda_in = 1'b1;
        #370;

        // 5. Uji reset sinkron saat sda_in bernilai 0 (t = 1200 ns s.d. 1500 ns)
        sda_in = 1'b0;
        #200;
        rst = 1'b1;
        #150;

        $finish;
    end

endmodule