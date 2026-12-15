`timescale 1ns / 1ps

module tb_bit_byte_cnt;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE     = 4'd0;
    localparam [3:0] ST_START    = 4'd1;
    localparam [3:0] ST_ADDR     = 4'd2;
    localparam [3:0] ST_ADDR_ACK = 4'd3;
    localparam [3:0] ST_WRITE    = 4'd4;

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

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_bit_byte_cnt.vcd");
        $dumpvars(0, tb_bit_byte_cnt);
        $monitor("t=%0t ns | rst=%b state=%0d bit_done=%b | bit_cnt=%0d | byte_done=%b",
                 $time, rst, state, bit_done, bit_cnt, byte_done);
    end

    // Skenario stimulus pengujian
    integer i;
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        rst      = 1'b1;
        state    = ST_IDLE;
        bit_done = 1'b0;
        #200;

        rst = 1'b0;
        #100;

        // 2. Uji di state non-transfer (ST_START) dengan pulsa bit_done
        // Ekspektasi: bit_cnt tetap 7 dan byte_done tetap 0
        state    = ST_START;
        bit_done = 1'b1;
        #100;
        bit_done = 1'b0;
        #100;

        // 3. Masuk ST_ADDR dan berikan 8 pulsa bit_done berturut-turut
        // Ekspektasi: bit_cnt turun 7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1 -> 0
        // Saat bit_cnt == 0 dan bit_done == 1 (pulsa ke-8), byte_done naik ke 1
        state = ST_ADDR;
        for (i = 0; i < 8; i = i + 1) begin
            #100;
            bit_done = 1'b1;
            #100;
            bit_done = 1'b0;
        end

        // 4. Transisi ke ST_ADDR_ACK -> bit_cnt kembali ke 7
        #100;
        state = ST_ADDR_ACK;
        #200;

        // 5. Masuk ST_WRITE dan uji reset di tengah hitungan bit
        state = ST_WRITE;
        #100;
        bit_done = 1'b1; #100; bit_done = 1'b0; #100; // bit_cnt -> 6
        bit_done = 1'b1; #100; bit_done = 1'b0; #100; // bit_cnt -> 5
        rst = 1'b1; // Reset paksa kembali ke 7
        #200;

        $finish;
    end

endmodule