`timescale 1ns / 1ps

module tb_sda_sampler;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_READ      = 4'd6;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg  [1:0] q_step;
    reg  [4:0] clk_cnt;
    reg        sda_sync_1;

    // Jalur pemantau keluaran dari DUT
    wire       sda_sample;

    // Instansiasi Unit Under Test (DUT)
    sda_sampler uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .q_step     (q_step),
        .clk_cnt    (clk_cnt),
        .sda_sync_1 (sda_sync_1),
        .sda_sample (sda_sample)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_sda_sampler.vcd");
        $dumpvars(0, tb_sda_sampler);
        $monitor("t=%0t ns | rst=%b state=%0d q=%0d cnt=%0d sda_sync_1=%b | sda_sample=%b",
                 $time, rst, state, q_step, clk_cnt, sda_sync_1, sda_sample);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        // Ekspektasi: sda_sample = 1 meskipun sda_sync_1 = 0
        rst        = 1'b1;
        state      = ST_IDLE;
        q_step     = 2'd0;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #200;

        rst = 1'b0;
        #100;

        // 2. Uji titik tengah (q_step=2, clk_cnt=0) pada state non-sampling (ST_ADDR)
        // Ekspektasi: sda_sample tetap 1 (diabaikan)
        state      = ST_ADDR;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 3. Masuk ST_ADDR_ACK, uji saat q_step=1 (belum tengah SCL tinggi)
        // Ekspektasi: sda_sample tetap 1
        state      = ST_ADDR_ACK;
        q_step     = 2'd1;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 4. Masuk titik sampling tepat (ST_ADDR_ACK, q_step=2, clk_cnt=0) dengan ACK (0)
        // Ekspektasi: Pada rising edge t=550 ns, sda_sample berubah menjadi 0
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 5. Geser ke clk_cnt=1 lalu sda_sync_1 naik ke 1 (simulasi glitch/transisi)
        // Ekspektasi: sda_sample tetap menahan nilai 0
        clk_cnt    = 5'd1;
        sda_sync_1 = 1'b1;
        #100;

        // 6. Masuk ST_READ di titik tengah (q_step=2, clk_cnt=0) dengan sda_sync_1 = 1
        // Ekspektasi: Pada rising edge t=750 ns, sda_sample berubah menjadi 1
        state      = ST_READ;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b1;
        #100;

        // 7. Masuk ST_WRITE_ACK di titik tengah (q_step=2, clk_cnt=0) dengan ACK (0)
        // Ekspektasi: Pada rising edge t=850 ns, sda_sample berubah menjadi 0
        state      = ST_WRITE_ACK;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 8. Uji reset sinkron kembali ke 1
        rst = 1'b1;
        #200;

        $finish;
    end

endmodule`timescale 1ns / 1ps

module tb_sda_sampler;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
    localparam [3:0] ST_READ      = 4'd6;
    localparam [3:0] ST_READ_NACK = 4'd7;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg  [1:0] q_step;
    reg  [4:0] clk_cnt;
    reg        sda_sync_1;

    // Jalur pemantau keluaran dari DUT
    wire       sda_sample;

    // Instansiasi Unit Under Test (DUT)
    sda_sampler uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .q_step     (q_step),
        .clk_cnt    (clk_cnt),
        .sda_sync_1 (sda_sync_1),
        .sda_sample (sda_sample)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_sda_sampler.vcd");
        $dumpvars(0, tb_sda_sampler);
        $monitor("t=%0t ns | rst=%b state=%0d q=%0d cnt=%0d sda_sync_1=%b | sda_sample=%b",
                 $time, rst, state, q_step, clk_cnt, sda_sync_1, sda_sample);
    end

    // Skenario stimulus pengujian (perubahan sinyal tepat pada falling edge clk_sys)
    initial begin
        // 1. Fase Reset Awal (t = 0..200 ns) -> Ekspektasi sda_sample = 1 meski sda_sync_1 = 0
        rst        = 1'b1;
        state      = ST_IDLE;
        q_step     = 2'd0;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #200;

        // 2. Lepas reset di ST_IDLE (t = 200..300 ns) -> Ekspektasi tetap 1
        rst = 1'b0;
        #100;

        // 3. Uji negatif state: ST_ADDR di titik tengah q=2, cnt=0 (t = 300..400 ns) -> Ekspektasi tetap 1
        state      = ST_ADDR;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 4. Uji negatif fase: ST_ADDR_ACK saat q=1, cnt=0 (t = 400..500 ns) -> Ekspektasi tetap 1
        state      = ST_ADDR_ACK;
        q_step     = 2'd1;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 5. Sampling valid di ST_ADDR_ACK (q=2, cnt=0) dengan ACK=0 (t = 500..600 ns) -> Ekspektasi 1 -> 0
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 6. Uji negatif clk_cnt: cnt=1 dengan sda_sync_1=1 (t = 600..700 ns) -> Ekspektasi tetap 0
        clk_cnt    = 5'd1;
        sda_sync_1 = 1'b1;
        #100;

        // 7. Sampling valid di ST_READ (q=2, cnt=0) dengan data=1 (t = 700..800 ns) -> Ekspektasi 0 -> 1
        state      = ST_READ;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b1;
        #100;

        // 8. Uji negatif state: ST_READ_NACK di q=2, cnt=0 dengan sda_sync_1=0 (t = 800..900 ns) -> Ekspektasi tetap 1
        state      = ST_READ_NACK;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 9. Sampling valid di ST_WRITE_ACK (q=2, cnt=0) dengan ACK=0 (t = 900..1000 ns) -> Ekspektasi 1 -> 0
        state      = ST_WRITE_ACK;
        q_step     = 2'd2;
        clk_cnt    = 5'd0;
        sda_sync_1 = 1'b0;
        #100;

        // 10. Uji prioritas reset saat syarat sampling ST_WRITE_ACK masih aktif (t = 1000..1200 ns) -> Ekspektasi 0 -> 1
        rst = 1'b1;
        #200;

        $finish;
    end

endmodule