`timescale 1ns / 1ps

module tb_rx_data_latch;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_WRITE     = 4'd4;
    localparam [3:0] ST_READ      = 4'd6;
    localparam [3:0] ST_READ_NACK = 4'd7;

    // Sinyal stimulus ke DUT
    reg        clk_sys;
    reg        rst;
    reg  [3:0] state;
    reg        byte_done;
    reg  [7:0] shift_reg;
    reg        sda_sample;

    // Jalur pemantau keluaran dari DUT
    wire [7:0] rx_data;

    // Instansiasi Unit Under Test (DUT)
    rx_data_latch uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .state      (state),
        .byte_done  (byte_done),
        .shift_reg  (shift_reg),
        .sda_sample (sda_sample),
        .rx_data    (rx_data)
    );

    // Pembangkit clock sistem 10 MHz (periode 100 ns, setengah periode 50 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Rekaman waveform VCD dan pemantauan konsol otomatis (format biner)
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_rx_data_latch.vcd");
        $dumpvars(0, tb_rx_data_latch);
        $monitor("t=%0t ns | rst=%b state=%0d byte_done=%b shift_reg=%08b sda_sample=%b | rx_data=%08b",
                 $time, rst, state, byte_done, shift_reg, sda_sample, rx_data);
    end

    // Skenario stimulus pengujian (perubahan sinyal tepat pada falling edge clk_sys)
    initial begin
        // 1. Fase Reset Awal (t = 0..200 ns) -> Ekspektasi rx_data = 00000000
        rst        = 1'b1;
        state      = ST_IDLE;
        byte_done  = 1'b0;
        shift_reg  = 8'b1111_1111;
        sda_sample = 1'b1;
        #200;

        // 2. Lepas reset di ST_IDLE (t = 200..300 ns) -> Ekspektasi tetap 00000000
        rst = 1'b0;
        #100;

        // 3. Uji negatif state: byte_done = 1 di ST_ADDR (t = 300..400 ns) -> Ekspektasi tetap 00000000
        state     = ST_ADDR;
        byte_done = 1'b1;
        #100;

        // 4. Uji negatif state: byte_done = 1 di ST_WRITE (t = 400..500 ns) -> Ekspektasi tetap 00000000
        state     = ST_WRITE;
        byte_done = 1'b1;
        #100;

        // 5. Uji negatif strobe: ST_READ saat byte_done = 0 (t = 500..600 ns) -> Ekspektasi tetap 00000000
        state      = ST_READ;
        byte_done  = 1'b0;
        shift_reg  = 8'b0101_0011; // shift_reg[6:0] = 1010011
        sda_sample = 1'b0;         // gabungan = 10100110
        #100;

        // 6. Penguncian 1 di ST_READ dengan sda_sample = 0 (t = 600..800 ns) -> Ekspektasi 10100110 lalu tahan
        byte_done = 1'b1;
        #100;
        byte_done = 1'b0;
        #100;

        // 7. Tahan data di ST_READ_NACK lalu ST_IDLE saat input berubah (t = 800..1000 ns) -> Ekspektasi tetap 10100110
        state      = ST_READ_NACK;
        shift_reg  = 8'b0000_0000;
        sda_sample = 1'b1;
        #100;
        state = ST_IDLE;
        #100;

        // 8. Penguncian 2 (overwrite) di ST_READ dengan shift_reg[7] = 1 dan sda_sample = 1 (t = 1000..1200 ns)
        // shift_reg = 10110100 -> shift_reg[7]=1 dibuang, shift_reg[6:0]=0110100, LSB=1 -> Ekspektasi 01101001
        state      = ST_READ;
        shift_reg  = 8'b1011_0100;
        sda_sample = 1'b1;
        byte_done  = 1'b1;
        #100;
        byte_done  = 1'b0;
        #100;
        
        // 9. Uji prioritas reset saat syarat penguncian aktif (t = 1200..1300 ns),
        //    lalu representasikan input modul hulu yang ikut tereset (t = 1300..1400 ns)
        rst        = 1'b1;
        state      = ST_READ;
        byte_done  = 1'b1;
        shift_reg  = 8'b1111_1111;
        sda_sample = 1'b1;
        #100;

        state      = ST_IDLE;
        byte_done  = 1'b0;
        shift_reg  = 8'b0000_0000;
        sda_sample = 1'b1;
        #100;
        $finish;
    end

endmodule