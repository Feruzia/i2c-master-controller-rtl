`timescale 1ns / 1ps

module tb_tx_input_latch;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE  = 4'd0;
    localparam [3:0] ST_START = 4'd1;
    localparam [3:0] ST_ADDR  = 4'd2;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg  [1:0] q_step;
    reg  [4:0] clk_cnt;
    reg  [6:0] addr;
    reg        rw;
    reg  [7:0] tx_data;

    // Jalur pemantau keluaran dari DUT
    wire [6:0] addr_reg;
    wire       rw_reg;
    wire [7:0] tx_data_reg;

    // Instansiasi Unit Under Test (DUT)
    tx_input_latch uut (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .state       (state),
        .q_step      (q_step),
        .clk_cnt     (clk_cnt),
        .addr        (addr),
        .rw          (rw),
        .tx_data     (tx_data),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_tx_input_latch.vcd");
        $dumpvars(0, tb_tx_input_latch);
        $monitor("t=%0t ns | rst=%b | state=%0d q=%0d cnt=%0d | in=(0x%02h,%b,0x%02h) | reg=(0x%02h,%b,0x%02h)",
                 $time, rst, state, q_step, clk_cnt, addr, rw, tx_data, addr_reg, rw_reg, tx_data_reg);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        rst     = 1'b1;
        state   = ST_IDLE;
        q_step  = 2'd0;
        clk_cnt = 5'd0;
        addr    = 7'h50;
        rw      = 1'b0;
        tx_data = 8'hA5;
        #200;

        // 2. Lepas reset di ST_IDLE (t = 200 ns s.d. 400 ns)
        // Ekspektasi: Register tetap 0 meskipun input host sudah diisi (0x50, 0, 0xA5)
        rst = 1'b0;
        #200;

        // 3. Masuk ST_START pada q_step = 0, clk_cnt = 0 (t = 400 ns s.d. 500 ns)
        // Ekspektasi: Pada rising edge t = 450 ns, register mengunci (0x50, 0, 0xA5)
        state   = ST_START;
        q_step  = 2'd0;
        clk_cnt = 5'd0;
        #100;

        // 4. Lanjut ke clk_cnt = 1, lalu host mengubah input menjadi (0x68, 1, 0x3C)
        // Ekspektasi: Register tetap mempertahankan (0x50, 0, 0xA5)
        clk_cnt = 5'd1;
        addr    = 7'h68;
        rw      = 1'b1;
        tx_data = 8'h3C;
        #200;

        // 5. Masuk ST_ADDR dengan q_step = 0, clk_cnt = 0 (t = 700 ns s.d. 900 ns)
        // Ekspektasi: Tidak mengunci ulang karena state bukan ST_START
        state   = ST_ADDR;
        q_step  = 2'd0;
        clk_cnt = 5'd0;
        #200;

        // 6. Transaksi baru dimulai lagi di ST_START (q_step = 0, clk_cnt = 0)
        // Ekspektasi: Pada rising edge t = 950 ns, register mengunci nilai baru (0x68, 1, 0x3C)
        state   = ST_START;
        q_step  = 2'd0;
        clk_cnt = 5'd0;
        #100;

        // 7. Uji reset sinkron di tengah jalan (t = 1000 ns s.d. 1200 ns)
        rst = 1'b1;
        #200;

        $finish;
    end

endmodule