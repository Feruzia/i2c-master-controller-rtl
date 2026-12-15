`timescale 1ns / 1ps

module tb_tx_frame_mux;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE     = 4'd0;
    localparam [3:0] ST_START    = 4'd1;
    localparam [3:0] ST_ADDR     = 4'd2;
    localparam [3:0] ST_ADDR_ACK = 4'd3;
    localparam [3:0] ST_WRITE    = 4'd4;
    localparam [3:0] ST_READ     = 4'd6;
    localparam [3:0] ST_STOP     = 4'd8;

    // Sinyal stimulus ke DUT
    reg  [3:0] state;
    reg  [6:0] addr_reg;
    reg        rw_reg;
    reg  [7:0] tx_data_reg;

    // Jalur pemantau keluaran dari DUT
    wire [7:0] frame_mux;

    // Instansiasi Unit Under Test (DUT)
    tx_frame_mux uut (
        .state       (state),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg),
        .frame_mux   (frame_mux)
    );

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9,0,"",6);
        $dumpfile("tb_tx_frame_mux.vcd");
        $dumpvars(0, tb_tx_frame_mux);
        $monitor("t=%0t ns | state=%0d | addr_reg=0x%02h rw_reg=%b tx_data_reg=0x%02h | frame_mux=0x%02h",
                 $time, state, addr_reg, rw_reg, tx_data_reg, frame_mux);
    end

    // Skenario stimulus pengujian kombinasional
    initial begin
        // 1. State awal ST_IDLE (t = 0 ns) -> Ekspektasi frame_mux = 0x00
        state       = ST_IDLE;
        addr_reg    = 7'h50; // biner: 101_0000
        rw_reg      = 1'b0;  // Write -> {7'h50, 1'b0} = 8'b1010_0000 = 0xA0
        tx_data_reg = 8'h3C;
        #100;

        // 2. Masuk ST_START (t = 100 ns) -> Ekspektasi frame_mux = 0x00
        state = ST_START;
        #100;

        // 3. Masuk ST_ADDR mode Write (t = 200 ns) -> Ekspektasi frame_mux = 0xA0
        state = ST_ADDR;
        #100;

        // 4. Ubah rw_reg menjadi Read saat masih di ST_ADDR (t = 300 ns) -> Ekspektasi frame_mux = 0xA1
        rw_reg = 1'b1;
        #100;

        // 5. Masuk ST_ADDR_ACK (t = 400 ns) -> Ekspektasi frame_mux = 0x00
        state = ST_ADDR_ACK;
        #100;

        // 6. Masuk ST_WRITE (t = 500 ns) -> Ekspektasi frame_mux = 0x3C
        state = ST_WRITE;
        #100;

        // 7. Masuk ST_READ dan ST_STOP (t = 600..800 ns) -> Ekspektasi frame_mux = 0x00
        state = ST_READ;
        #100;
        state = ST_STOP;
        #100;

        $finish;
    end

endmodule