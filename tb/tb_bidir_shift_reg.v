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

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_bidir_shift_reg.vcd");
        $dumpvars(0, tb_bidir_shift_reg);
        $monitor("t=%0t ns | rst=%b state=%0d bit_cnt=%0d bit_done=%b | shift_reg=0x%02h (MSB=%b)",
                 $time, rst, state, bit_cnt, bit_done, shift_reg, shift_reg[7]);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal
        rst        = 1'b1;
        state      = ST_IDLE;
        q_step     = 2'd0;
        clk_cnt    = 5'd0;
        bit_cnt    = 3'd7;
        bit_done   = 1'b0;
        frame_mux  = 8'hA5; // 8'b1010_0101
        sda_sample = 1'b0;
        #200;

        rst = 1'b0;
        #100;

        // =====================================================================
        // 2. SKENARIO A: Parallel Load & Shift-Left Transmit (ST_ADDR)
        // =====================================================================
        // Muat paralel frame_mux = 8'hA5 saat q_step=0, clk_cnt=0, bit_cnt=7
        state   = ST_ADDR;
        q_step  = 2'd0;
        clk_cnt = 5'd0;
        bit_cnt = 3'd7;
        #100; // Rising edge t=350 ns -> shift_reg menjadi 0xA5

        // Simulasikan akhir bit ke-7 (bit_cnt masih 7 saat bit_done=1)
        // Ekspektasi: tidak menggeser karena bit_cnt == 7
        q_step   = 2'd3;
        clk_cnt  = 5'd24;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // Geser keluar sisa bit (bit_cnt = 6, 5, 4) -> 0xA5 << 1 = 0x4A, 0x94, 0x28
        bit_cnt  = 3'd6;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        bit_cnt  = 3'd5;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        bit_cnt  = 3'd4;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // =====================================================================
        // 3. SKENARIO B: Shift-Left Receive (ST_READ)
        // =====================================================================
        // Reset dulu ke 0x00 sebelum uji masuk serial
        rst = 1'b1;
        #100;
        rst = 1'b0;

        state   = ST_READ;
        bit_cnt = 3'd6;

        // Masukkan 4 bit serial: 1, 0, 1, 1 -> harus terbentuk nibble 4'b1011 (0x0B)
        sda_sample = 1'b1; bit_done = 1'b1; #100; bit_done = 1'b0; #100;
        bit_cnt = 3'd5;
        sda_sample = 1'b0; bit_done = 1'b1; #100; bit_done = 1'b0; #100;
        bit_cnt = 3'd4;
        sda_sample = 1'b1; bit_done = 1'b1; #100; bit_done = 1'b0; #100;
        bit_cnt = 3'd3;
        sda_sample = 1'b1; bit_done = 1'b1; #100; bit_done = 1'b0; #100;

        $finish;
    end

endmodule