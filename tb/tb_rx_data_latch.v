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

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_rx_data_latch.vcd");
        $dumpvars(0, tb_rx_data_latch);
        $monitor("t=%0t ns | rst=%b state=%0d byte_done=%b shift_reg=0x%02h sda_sample=%b | rx_data=0x%02h",
                 $time, rst, state, byte_done, shift_reg, sda_sample, rx_data);
    end

    // Skenario stimulus pengujian
    initial begin
        // 1. Fase Reset Awal (t = 0 ns s.d. 200 ns)
        rst        = 1'b1;
        state      = ST_IDLE;
        byte_done  = 1'b0;
        shift_reg  = 8'hFF;
        sda_sample = 1'b1;
        #200;

        rst = 1'b0;
        #100;

        // 2. Uji byte_done aktif saat state bukan ST_READ (misal ST_ADDR dan ST_WRITE)
        // Ekspektasi: rx_data tetap 0x00
        state     = ST_ADDR;
        byte_done = 1'b1;
        #100;
        byte_done = 1'b0;
        #100;

        state     = ST_WRITE;
        byte_done = 1'b1;
        #100;
        byte_done = 1'b0;
        #100;

        // 3. Masuk ST_READ saat byte_done masih 0 (bit ke-1 s.d. bit ke-7 sedang masuk)
        // Ekspektasi: rx_data tetap 0x00
        state      = ST_READ;
        shift_reg  = 8'b0101_0011; // 7 bit terbawah = 7'b101_0011
        sda_sample = 1'b0;         // Bit LSB ke-8 = 0 -> gabungan = 8'b1010_0110 = 0xA6
        #100;

        // 4. Akhir bit ke-8 di ST_READ (byte_done = 1)
        // Ekspektasi: Pada rising edge t=850 ns, rx_data mengunci nilai 0xA6
        byte_done = 1'b1;
        #100;
        byte_done = 1'b0;
        #100;

        // 5. Pindah ke ST_READ_NACK lalu ST_IDLE dan ubah shift_reg menjadi 0x00
        // Ekspektasi: rx_data tetap mempertahankan 0xA6 untuk dibaca host
        state      = ST_READ_NACK;
        shift_reg  = 8'h00;
        sda_sample = 1'b1;
        #200;

        state = ST_IDLE;
        #200;

        // 6. Uji reset sinkron kembali ke 0x00
        rst = 1'b1;
        #200;

        $finish;
    end

endmodule