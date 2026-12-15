`timescale 1ns / 1ps

module tb_sda_oe_gen;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE     = 4'd4;
    localparam [3:0] ST_READ      = 4'd6;
    localparam [3:0] ST_READ_NACK = 4'd7;
    localparam [3:0] ST_STOP      = 4'd8;

    // Sinyal stimulus ke DUT
    reg  [3:0] state;
    reg  [1:0] q_step;
    reg  [7:0] shift_reg;

    // Jalur pemantau keluaran dari DUT
    wire       sda_oe;
    wire       sda_bus_sim; // Simulasi level fisik jalur SDA pull-up (~sda_oe)

    assign sda_bus_sim = ~sda_oe;

    // Instansiasi Unit Under Test (DUT)
    sda_oe_gen uut (
        .state     (state),
        .q_step    (q_step),
        .shift_reg (shift_reg),
        .sda_oe    (sda_oe)
    );

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_sda_oe_gen.vcd");
        $dumpvars(0, tb_sda_oe_gen);
        $monitor("t=%0t ns | state=%0d q_step=%0d shift_reg[7]=%b | sda_oe=%b (SDA_bus=%b)",
                 $time, state, q_step, shift_reg[7], sda_oe, sda_bus_sim);
    end

    // Task bantu untuk menyapu q_step dari 0 ke 3 pada suatu state
    task sweep_q_step;
        input [3:0] target_state;
        integer q;
        begin
            state = target_state;
            for (q = 0; q < 4; q = q + 1) begin
                q_step = q[1:0];
                #100;
            end
        end
    endtask

    // Skenario stimulus pengujian seluruh cabang FC-13
    initial begin
        shift_reg = 8'h80; // MSB = 1

        // 1. Uji ST_IDLE -> sda_oe selalu 0 (SDA_bus = 1)
        sweep_q_step(ST_IDLE);

        // 2. Uji ST_START -> sda_oe = 1 saat q_step != 0 (SDA_bus: 1,0,0,0)
        sweep_q_step(ST_START);

        // 3. Uji ST_ADDR dengan MSB = 1 -> sda_oe = 0 (SDA_bus = 1)
        shift_reg = 8'b1000_0000;
        sweep_q_step(ST_ADDR);

        // 4. Uji ST_WRITE dengan MSB = 0 -> sda_oe = 1 (SDA_bus = 0)
        shift_reg = 8'b0111_1111;
        sweep_q_step(ST_WRITE);

        // 5. Uji ST_ADDR_ACK, ST_READ, dan ST_READ_NACK -> master melepas SDA (sda_oe = 0)
        state = ST_ADDR_ACK;  q_step = 2'd2; #100;
        state = ST_READ;      q_step = 2'd2; #100;
        state = ST_READ_NACK; q_step = 2'd2; #100;

        // 6. Uji ST_STOP -> sda_oe = 1 saat q_step != 3 (SDA_bus: 0,0,0,1)
        sweep_q_step(ST_STOP);

        // 7. Kembali ke ST_IDLE
        sweep_q_step(ST_IDLE);

        $finish;
    end

endmodule