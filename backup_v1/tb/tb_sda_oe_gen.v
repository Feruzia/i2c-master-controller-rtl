`timescale 1ns / 1ps

module tb_sda_oe_gen;

    // Parameter 9 state FSM kanonis
    localparam [3:0] ST_IDLE      = 4'd0;
    localparam [3:0] ST_START     = 4'd1;
    localparam [3:0] ST_ADDR      = 4'd2;
    localparam [3:0] ST_ADDR_ACK  = 4'd3;
    localparam [3:0] ST_WRITE     = 4'd4;
    localparam [3:0] ST_WRITE_ACK = 4'd5;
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

    // Rekaman waveform VCD dan pemantauan konsol otomatis
    initial begin
        $timeformat(-9, 0, "", 6);
        $dumpfile("tb_sda_oe_gen.vcd");
        $dumpvars(0, tb_sda_oe_gen);
        $monitor("t=%0t ns | state=%0d q_step=%0d shift_reg[7]=%b | sda_oe=%b (SDA_bus=%b)",
                 $time, state, q_step, shift_reg[7], sda_oe, sda_bus_sim);
    end

    // Task bantu untuk menyapu indeks q_step dari 0 ke 3 pada suatu state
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

    // Skenario stimulus pengujian seluruh 9 state dan polaritas MSB FC-13
    initial begin
        // 1. Uji negatif ST_IDLE (MSB = 0) -> sda_oe selalu 0 (SDA_bus = 1,1,1,1)
        shift_reg = 8'b0000_0000;
        sweep_q_step(ST_IDLE);

        // 2. Uji ST_START -> sda_oe = 1 saat q_step != 0 (SDA_bus = 1,0,0,0)
        sweep_q_step(ST_START);

        // 3. Uji ST_ADDR dengan MSB = 1 -> sda_oe = 0 (SDA_bus = 1,1,1,1)
        shift_reg = 8'b1000_0000;
        sweep_q_step(ST_ADDR);

        // 4. Uji ST_ADDR dengan MSB = 0 -> sda_oe = 1 (SDA_bus = 0,0,0,0)
        shift_reg = 8'b0111_1111;
        sweep_q_step(ST_ADDR);

        // 5. Uji negatif ST_ADDR_ACK (MSB = 0) -> master melepas SDA, sda_oe = 0 (SDA_bus = 1,1,1,1)
        shift_reg = 8'b0000_0000;
        sweep_q_step(ST_ADDR_ACK);

        // 6. Uji ST_WRITE dengan MSB = 0 -> sda_oe = 1 (SDA_bus = 0,0,0,0)
        shift_reg = 8'b0111_1111;
        sweep_q_step(ST_WRITE);

        // 7. Uji ST_WRITE dengan MSB = 1 -> sda_oe = 0 (SDA_bus = 1,1,1,1)
        shift_reg = 8'b1000_0000;
        sweep_q_step(ST_WRITE);

        // 8. Uji negatif ST_WRITE_ACK, ST_READ, dan ST_READ_NACK (MSB = 0) -> sda_oe selalu 0 (SDA_bus = 1)
        shift_reg = 8'b0000_0000;
        sweep_q_step(ST_WRITE_ACK);
        sweep_q_step(ST_READ);
        sweep_q_step(ST_READ_NACK);

        // 9. Uji ST_STOP -> sda_oe = 1 saat q_step != 3 (SDA_bus = 0,0,0,1)
        sweep_q_step(ST_STOP);

        // 10. Kembali ke ST_IDLE dengan q_step = 0 (kondisi pencacah berhenti) -> sda_oe = 0 (SDA_bus = 1)
        state  = ST_IDLE;
        q_step = 2'd0;
        #100;

        $finish;
    end

endmodule