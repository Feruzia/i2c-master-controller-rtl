`timescale 1ns / 1ps

module tb_i2c_ctrl_fsm;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg        start_pulse;
    reg        sda_sync_1;
    reg        rw_reg;
    reg  [1:0] q_step;
    reg        q2_start;
    reg        bit_done;
    reg        byte_done;
    reg        sda_sample;

    wire       timer_en;
    wire       cnt_en;
    wire       frame_sel;
    wire       rx_mode;
    wire       latch_en;
    wire       load_en;
    wire       shift_en;
    wire       cnt_load;
    wire       sample_en;
    wire       rx_capture_en;
    wire       scl_drive_low;
    wire [1:0] sda_mode;
    wire       done_set;
    wire       ack_err_set;

    i2c_ctrl_fsm uut (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .start_pulse   (start_pulse),
        .sda_sync_1    (sda_sync_1),
        .rw_reg        (rw_reg),
        .q_step        (q_step),
        .q2_start      (q2_start),
        .bit_done      (bit_done),
        .byte_done     (byte_done),
        .sda_sample    (sda_sample),
        .timer_en      (timer_en),
        .cnt_en        (cnt_en),
        .frame_sel     (frame_sel),
        .rx_mode       (rx_mode),
        .latch_en      (latch_en),
        .load_en       (load_en),
        .shift_en      (shift_en),
        .cnt_load      (cnt_load),
        .sample_en     (sample_en),
        .rx_capture_en (rx_capture_en),
        .scl_drive_low (scl_drive_low),
        .sda_mode      (sda_mode),
        .done_set      (done_set),
        .ack_err_set   (ack_err_set)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    // Default NBA agar semua strobe turun serentak di posedge clk_sys bersama state
    task clear_inputs_nba;
        begin
            rst         <= 1'b0;
            start_pulse <= 1'b0;
            sda_sync_1  <= 1'b1;
            rw_reg      <= 1'b0;
            q_step      <= 2'd0;
            q2_start    <= 1'b0;
            bit_done    <= 1'b0;
            byte_done   <= 1'b0;
            sda_sample  <= 1'b0;
        end
    endtask

    // Jalankan 1 bit penuh secara alami: q_step = 0 -> 1 -> 2 (q2_start) -> 3 (bit_done)
    task run_bit;
        input [3:0] exp_state;
        input       rw_val;
        input       byte_end;
        input       sda_samp_val;
        inout integer err_out;

        integer q;
        reg       exp_timer;
        reg       exp_cnt_en;
        reg       exp_fsel;
        reg       exp_rx_m;
        reg       exp_latch;
        reg       exp_load;
        reg       exp_shift;
        reg       exp_cnt_l;
        reg       exp_samp;
        reg       exp_cap;
        reg       exp_scl;
        reg [1:0] exp_sda;
        reg       exp_done;
        reg       exp_err;
        reg [14:0] exp_out;
        reg [14:0] got_out;
        begin
            for (q = 0; q < 4; q = q + 1) begin
                @(posedge clk_sys);
                clear_inputs_nba;
                rw_reg     <= rw_val;
                q_step     <= q[1:0];
                q2_start   <= (q == 2) ? 1'b1 : 1'b0;
                bit_done   <= (q == 3) ? 1'b1 : 1'b0;
                byte_done  <= ((q == 3) && byte_end) ? 1'b1 : 1'b0;
                sda_sample <= sda_samp_val;
                #1;

                // Nilai default seluruh ekspektasi output
                exp_timer  = 1'b0;
                exp_cnt_en = 1'b0;
                exp_fsel   = 1'b0;
                exp_rx_m   = 1'b0;
                exp_latch  = 1'b0;
                exp_load   = 1'b0;
                exp_shift  = 1'b0;
                exp_cnt_l  = 1'b0;
                exp_samp   = 1'b0;
                exp_cap    = 1'b0;
                exp_scl    = 1'b0;
                exp_sda    = 2'b00;
                exp_done   = 1'b0;
                exp_err    = 1'b0;

                case (exp_state)
                    4'd1: begin // ST_START
                        exp_timer = 1'b1;
                        exp_load  = (q == 3) ? 1'b1 : 1'b0;
                        exp_cnt_l = (q == 3) ? 1'b1 : 1'b0;
                        exp_scl   = (q == 3) ? 1'b1 : 1'b0;
                        exp_sda   = (q != 0) ? 2'b01 : 2'b00;
                    end
                    4'd2, 4'd4: begin // ST_ADDR, ST_WRITE
                        exp_timer  = 1'b1;
                        exp_cnt_en = 1'b1;
                        exp_shift  = ((q == 3) && !byte_end) ? 1'b1 : 1'b0;
                        exp_scl    = ((q == 0) || (q == 3)) ? 1'b1 : 1'b0;
                        exp_sda    = 2'b10;
                    end
                    4'd3: begin // ST_ADDR_ACK
                        exp_timer = 1'b1;
                        exp_fsel  = 1'b1;
                        exp_load  = ((q == 3) && !sda_samp_val && !rw_val) ? 1'b1 : 1'b0;
                        exp_cnt_l = ((q == 3) && !sda_samp_val) ? 1'b1 : 1'b0;
                        exp_samp  = (q == 2) ? 1'b1 : 1'b0;
                        exp_scl   = ((q == 0) || (q == 3)) ? 1'b1 : 1'b0;
                        exp_sda   = 2'b00;
                        exp_err   = ((q == 3) && sda_samp_val) ? 1'b1 : 1'b0;
                    end
                    4'd5: begin // ST_WRITE_ACK
                        exp_timer = 1'b1;
                        exp_samp  = (q == 2) ? 1'b1 : 1'b0;
                        exp_scl   = ((q == 0) || (q == 3)) ? 1'b1 : 1'b0;
                        exp_sda   = 2'b00;
                        exp_err   = ((q == 3) && sda_samp_val) ? 1'b1 : 1'b0;
                    end
                    4'd6: begin // ST_READ
                        exp_timer  = 1'b1;
                        exp_cnt_en = 1'b1;
                        exp_rx_m   = 1'b1;
                        exp_shift  = ((q == 3) && !byte_end) ? 1'b1 : 1'b0;
                        exp_samp   = (q == 2) ? 1'b1 : 1'b0;
                        exp_cap    = ((q == 3) && byte_end) ? 1'b1 : 1'b0;
                        exp_scl    = ((q == 0) || (q == 3)) ? 1'b1 : 1'b0;
                        exp_sda    = 2'b00;
                    end
                    4'd7: begin // ST_READ_NACK
                        exp_timer = 1'b1;
                        exp_scl   = ((q == 0) || (q == 3)) ? 1'b1 : 1'b0;
                        exp_sda   = 2'b00;
                    end
                    4'd8: begin // ST_STOP
                        exp_timer = 1'b1;
                        exp_scl   = (q == 0) ? 1'b1 : 1'b0;
                        exp_sda   = (q != 3) ? 2'b01 : 2'b00;
                        exp_done  = (q == 3) ? 1'b1 : 1'b0;
                    end
                    default: begin
                        // tetap 0
                    end
                endcase

                exp_out = {exp_timer, exp_cnt_en, exp_fsel, exp_rx_m, exp_latch,
                           exp_load, exp_shift, exp_cnt_l, exp_samp, exp_cap,
                           exp_scl, exp_sda, exp_done, exp_err};
                got_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en,
                           load_en, shift_en, cnt_load, sample_en, rx_capture_en,
                           scl_drive_low, sda_mode, done_set, ack_err_set};

                if (uut.state !== exp_state) begin
                    $display("[FAIL] State mismatch q=%0d: got=%0d exp=%0d",
                             q, uut.state, exp_state);
                    err_out = err_out + 1;
                end
                if (got_out !== exp_out) begin
                    $display("[FAIL] Output mismatch state=%0d q=%0d rw=%b byte_end=%b sda=%b: got=%b exp=%b",
                             exp_state, q, rw_val, byte_end, sda_samp_val, got_out, exp_out);
                    err_out = err_out + 1;
                end
            end
        end
    endtask

    initial begin : test_seq
        integer err_cnt;
        integer val;
        integer q;
        reg [14:0] all_out;
        err_cnt = 0;

        // 0. Reset awal -> ST_IDLE, seluruh 14 output = 0
        rst         = 1'b1;
        start_pulse = 1'b0;
        sda_sync_1  = 1'b1;
        rw_reg      = 1'b0;
        q_step      = 2'd0;
        q2_start    = 1'b0;
        bit_done    = 1'b0;
        byte_done   = 1'b0;
        sda_sample  = 1'b0;
        @(posedge clk_sys); #1;
        all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en,
                   shift_en, cnt_load, sample_en, rx_capture_en, scl_drive_low,
                   sda_mode, done_set, ack_err_set};
        if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
            $display("[FAIL] Reset outputs tidak 0: state=%0d out=%b", uut.state, all_out);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset ST_IDLE: seluruh 14 output = 0");
        end

        // 1. Tolak start bila sda_sync_1 = 0 (bus sibuk)
        @(posedge clk_sys);
        clear_inputs_nba;
        start_pulse <= 1'b1;
        sda_sync_1  <= 1'b0;
        #1;
        if (latch_en !== 1'b0) begin
            $display("[FAIL] Bus busy reject: latch_en=%b (harap 0)", latch_en);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys);
        clear_inputs_nba;
        #1;
        if ((timer_en !== 1'b0) || (uut.state !== 4'd0)) begin
            $display("[FAIL] Bus busy reject: keluar dari ST_IDLE (state=%0d)", uut.state);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Bus busy (sda_sync_1=0) ditolak");
        end

        // 2. Jalur Write penuh + Data NACK (setiap bit berurutan q_step = 0 -> 1 -> 2 -> 3)
        @(posedge clk_sys);
        clear_inputs_nba;
        start_pulse <= 1'b1;
        #1;
        if (latch_en !== 1'b1) begin
            $display("[FAIL] enter_start (Write): latch_en=%b (harap 1)", latch_en);
            err_cnt = err_cnt + 1;
        end
        run_bit(4'd1, 1'b0, 1'b0, 1'b0, err_cnt); // ST_START
        run_bit(4'd2, 1'b0, 1'b0, 1'b0, err_cnt); // ST_ADDR (mid-byte)
        run_bit(4'd2, 1'b0, 1'b1, 1'b0, err_cnt); // ST_ADDR (bit terakhir)
        run_bit(4'd3, 1'b0, 1'b0, 1'b0, err_cnt); // ST_ADDR_ACK (ACK Write)
        run_bit(4'd4, 1'b0, 1'b0, 1'b0, err_cnt); // ST_WRITE (mid-byte)
        run_bit(4'd4, 1'b0, 1'b1, 1'b0, err_cnt); // ST_WRITE (bit terakhir)
        run_bit(4'd5, 1'b0, 1'b0, 1'b1, err_cnt); // ST_WRITE_ACK (Data NACK)
        run_bit(4'd8, 1'b0, 1'b0, 1'b0, err_cnt); // ST_STOP

        // 1 siklus ST_IDLE bersih
        @(posedge clk_sys);
        clear_inputs_nba;
        #1;
        all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en,
                   shift_en, cnt_load, sample_en, rx_capture_en, scl_drive_low,
                   sda_mode, done_set, ack_err_set};
        if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
            $display("[FAIL] Post-Write ST_IDLE tidak bersih (state=%0d out=%b)", uut.state, all_out);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Jalur Write penuh + Data NACK + ST_START/ST_STOP (q=0..3)");
        end

        // 3. Jalur Read penuh (rw_reg=1) + ST_READ_NACK (setiap bit q_step = 0 -> 1 -> 2 -> 3)
        @(posedge clk_sys);
        clear_inputs_nba;
        start_pulse <= 1'b1;
        #1;
        if (latch_en !== 1'b1) begin
            $display("[FAIL] enter_start (Read): latch_en=%b (harap 1)", latch_en);
            err_cnt = err_cnt + 1;
        end
        run_bit(4'd1, 1'b1, 1'b0, 1'b0, err_cnt); // ST_START
        run_bit(4'd2, 1'b1, 1'b0, 1'b0, err_cnt); // ST_ADDR (mid-byte)
        run_bit(4'd2, 1'b1, 1'b1, 1'b0, err_cnt); // ST_ADDR (bit terakhir)
        run_bit(4'd3, 1'b1, 1'b0, 1'b0, err_cnt); // ST_ADDR_ACK (ACK Read)
        run_bit(4'd6, 1'b1, 1'b0, 1'b0, err_cnt); // ST_READ (mid-byte)
        run_bit(4'd6, 1'b1, 1'b1, 1'b0, err_cnt); // ST_READ (bit terakhir)
        run_bit(4'd7, 1'b1, 1'b0, 1'b1, err_cnt); // ST_READ_NACK (master NACK -> ack_err_set=0)
        run_bit(4'd8, 1'b1, 1'b0, 1'b0, err_cnt); // ST_STOP

        @(posedge clk_sys);
        clear_inputs_nba;
        #1;
        all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en,
                   shift_en, cnt_load, sample_en, rx_capture_en, scl_drive_low,
                   sda_mode, done_set, ack_err_set};
        if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
            $display("[FAIL] Post-Read ST_IDLE tidak bersih (state=%0d out=%b)", uut.state, all_out);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Jalur Read penuh + ST_READ_NACK (q=0..3)");
        end

        // 4. Jalur Address NACK -> langsung ST_STOP (setiap bit q_step = 0 -> 1 -> 2 -> 3)
        @(posedge clk_sys);
        clear_inputs_nba;
        start_pulse <= 1'b1;
        #1;
        if (latch_en !== 1'b1) begin
            $display("[FAIL] enter_start (Addr NACK): latch_en=%b (harap 1)", latch_en);
            err_cnt = err_cnt + 1;
        end
        run_bit(4'd1, 1'b0, 1'b0, 1'b0, err_cnt); // ST_START
        run_bit(4'd2, 1'b0, 1'b0, 1'b0, err_cnt); // ST_ADDR (mid-byte)
        run_bit(4'd2, 1'b0, 1'b1, 1'b0, err_cnt); // ST_ADDR (bit terakhir)
        run_bit(4'd3, 1'b0, 1'b0, 1'b1, err_cnt); // ST_ADDR_ACK (NACK -> langsung ST_STOP)
        run_bit(4'd8, 1'b0, 1'b0, 1'b0, err_cnt); // ST_STOP

        @(posedge clk_sys);
        clear_inputs_nba;
        #1;
        all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en,
                   shift_en, cnt_load, sample_en, rx_capture_en, scl_drive_low,
                   sda_mode, done_set, ack_err_set};
        if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
            $display("[FAIL] Post-AddrNACK ST_IDLE tidak bersih (state=%0d out=%b)", uut.state, all_out);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Jalur Address NACK langsung ke ST_STOP (q=0..3)");
        end

        // 5. Uji state ilegal 4'd9..4'd15 dengan seluruh pemicu aktif & variasi q_step (0 dan 3)
        for (val = 9; val <= 15; val = val + 1) begin
            for (q = 0; q <= 3; q = q + 3) begin
                @(negedge clk_sys);
                force uut.state = val[3:0];
                rst         = 1'b0;
                start_pulse = 1'b1;
                sda_sync_1  = 1'b1;
                rw_reg      = 1'b1;
                q_step      = q[1:0];
                q2_start    = 1'b1;
                bit_done    = 1'b1;
                byte_done   = 1'b1;
                sda_sample  = 1'b1;
                #1;
                all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en,
                           load_en, shift_en, cnt_load, sample_en,
                           rx_capture_en, scl_drive_low, sda_mode,
                           done_set, ack_err_set};
                if (all_out !== 15'd0) begin
                    $display("[FAIL] Illegal state %0d q=%0d: out=%b (harap 0)", val, q, all_out);
                    err_cnt = err_cnt + 1;
                end
                release uut.state;
                @(posedge clk_sys);
                clear_inputs_nba;
                #1;
                all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en,
                           load_en, shift_en, cnt_load, sample_en,
                           rx_capture_en, scl_drive_low, sda_mode,
                           done_set, ack_err_set};
                if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
                    $display("[FAIL] Illegal state %0d q=%0d: recovery state=%0d out=%b",
                             val, q, uut.state, all_out);
                    err_cnt = err_cnt + 1;
                end
            end
        end
        if (err_cnt == 0) begin
            $display("[PASS] Seluruh state ilegal 4'd9..4'd15 (q=0,3) -> 14 output=0 & kembali ST_IDLE bersih");
        end

        // 6. Reset sinkron di tengah state aktif (ST_ADDR Q0->Q1) + ekor 1 siklus penuh
        @(posedge clk_sys);
        clear_inputs_nba;
        start_pulse <= 1'b1;
        #1;
        run_bit(4'd1, 1'b0, 1'b0, 1'b0, err_cnt); // ST_START q=0..3
        @(posedge clk_sys);
        clear_inputs_nba;
        q_step <= 2'd0;
        #1; // ST_ADDR Q0
        @(posedge clk_sys);
        clear_inputs_nba;
        q_step <= 2'd1;
        #1; // ST_ADDR Q1
        if ((uut.state !== 4'd2) || (timer_en !== 1'b1) || (cnt_en !== 1'b1) || (sda_mode !== 2'b10)) begin
            $display("[FAIL] Pre-reset ST_ADDR: state=%0d t=%b cnt=%b sda=%b",
                     uut.state, timer_en, cnt_en, sda_mode);
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        all_out = {timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en,
                   shift_en, cnt_load, sample_en, rx_capture_en, scl_drive_low,
                   sda_mode, done_set, ack_err_set};
        if ((uut.state !== 4'd0) || (all_out !== 15'd0)) begin
            $display("[FAIL] Sync reset mid-run: state=%0d out=%b (harap 0,0)", uut.state, all_out);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run (ST_ADDR) -> ST_IDLE & 14 output=0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_i2c_ctrl_fsm PASS (0 error)");
        end else begin
            $display("RESULT: tb_i2c_ctrl_fsm FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
