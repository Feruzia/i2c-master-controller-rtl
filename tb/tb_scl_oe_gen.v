`timescale 1ns / 1ps

module tb_scl_oe_gen;

    // Parameter state untuk stimulus
    localparam [3:0] ST_IDLE     = 4'd0;
    localparam [3:0] ST_START    = 4'd1;
    localparam [3:0] ST_ADDR     = 4'd2;
    localparam [3:0] ST_ADDR_ACK = 4'd3;
    localparam [3:0] ST_STOP     = 4'd8;

    // Sinyal stimulus ke DUT
    reg  [3:0] state;
    reg  [1:0] q_step;

    // Jalur pemantau keluaran dari DUT
    wire       scl_oe;
    wire       scl_bus_sim; // Simulasi level fisik jalur SCL pull-up (~scl_oe)

    assign scl_bus_sim = ~scl_oe;

    // Instansiasi Unit Under Test (DUT)
    scl_oe_gen uut (
        .state  (state),
        .q_step (q_step),
        .scl_oe (scl_oe)
    );

    // Rekaman waveform VCD dan pemantauan otomatis
    initial begin
        $dumpfile("tb_scl_oe_gen.vcd");
        $dumpvars(0, tb_scl_oe_gen);
        $monitor("t=%0t ns | state=%0d q_step=%0d | scl_oe=%b (SCL_bus=%b)",
                 $time, state, q_step, scl_oe, scl_bus_sim);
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

    // Skenario stimulus pengujian seluruh cabang FC-12
    initial begin
        // 1. Uji ST_IDLE -> scl_oe selalu 0 (SCL_bus = 1)
        sweep_q_step(ST_IDLE);

        // 2. Uji ST_START -> scl_oe = 1 hanya saat q_step = 3 (SCL_bus: 1,1,1,0)
        sweep_q_step(ST_START);

        // 3. Uji ST_ADDR -> scl_oe = 1 saat q_step = 0 dan 3 (SCL_bus: 0,1,1,0)
        sweep_q_step(ST_ADDR);

        // 4. Uji ST_ADDR_ACK -> pola sama dengan ST_ADDR (SCL_bus: 0,1,1,0)
        sweep_q_step(ST_ADDR_ACK);

        // 5. Uji ST_STOP -> scl_oe = 1 hanya saat q_step = 0 (SCL_bus: 0,1,1,1)
        sweep_q_step(ST_STOP);

        // 6. Kembali ke ST_IDLE
        sweep_q_step(ST_IDLE);

        $finish;
    end

endmodule