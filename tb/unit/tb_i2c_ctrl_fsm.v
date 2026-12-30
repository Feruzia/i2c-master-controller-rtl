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

    task clear_inputs;
        begin
            start_pulse = 1'b0;
            sda_sync_1  = 1'b1;
            rw_reg      = 1'b0;
            q_step      = 2'd0;
            q2_start    = 1'b0;
            bit_done    = 1'b0;
            byte_done   = 1'b0;
            sda_sample  = 1'b0;
        end
    endtask

    initial begin : test_seq
        integer err_cnt;
        integer val;
        integer q;
        reg [14:0] all_out;
        err_cnt = 0;

        clear_inputs;
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if ({timer_en, cnt_en, frame_sel, rx_mode, latch_en, load_en, shift_en,
             cnt_load, sample_en, rx_capture_en, scl_drive_low, sda_mode,
             done_set, ack_err_set} !== 15'd0) begin
            $display("[FAIL] Reset outputs tidak 0");
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset ST_IDLE: seluruh 14 output = 0");
        end

        // 1. Tolak start bila sda_sync_1 = 0
        @(negedge clk_sys);
        rst         = 1'b0;
        start_pulse = 1'b1;
        sda_sync_1  = 1'b0;
        #1;
        if (latch_en !== 1'b0) begin
            $display("[FAIL] Bus busy reject: latch_en=%b (harap 0)", latch_en);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (timer_en !== 1'b0) begin
            $display("[FAIL] Bus busy reject: keluar dari ST_IDLE");
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Bus busy (sda_sync_1=0) ditolak");
        end

        // 2. Jalur Write penuh + Data NACK (ST_IDLE -> START -> ADDR -> ADDR_ACK -> WRITE -> WRITE_ACK -> STOP -> IDLE)
        @(negedge clk_sys);
        clear_inputs;
        start_pulse = 1'b1;
        sda_sync_1  = 1'b1;
        #1;
        if (latch_en !== 1'b1) begin
            $display("[FAIL] enter_start: latch_en=%b (harap 1)", latch_en);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_START

        // Cek gelombang ST_START q_step 0..3
        for (q = 0; q < 4; q = q + 1) begin
            @(negedge clk_sys);
            clear_inputs;
            q_step = q[1:0];
            #1;
            if ((timer_en !== 1'b1) ||
                (scl_drive_low !== (q == 3)) ||
                (sda_mode !== ((q != 0) ? 2'b01 : 2'b00))) begin
                $display("[FAIL] ST_START q=%0d: t=%b scl=%b sda=%b", q, timer_en, scl_drive_low, sda_mode);
                err_cnt = err_cnt + 1;
            end
        end
        @(negedge clk_sys);
        bit_done = 1'b1;
        #1;
        if ((load_en !== 1'b1) || (cnt_load !== 1'b1)) begin
            $display("[FAIL] enter_addr: load_en=%b cnt_load=%b", load_en, cnt_load);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_ADDR

        // ST_ADDR: shift_en saat bit_done && !byte_done, sda_mode = 2'b10
        @(negedge clk_sys);
        clear_inputs;
        q_step   = 2'd0;
        bit_done = 1'b1;
        #1;
        if ((cnt_en !== 1'b1) || (rx_mode !== 1'b0) || (shift_en !== 1'b1) ||
            (sda_mode !== 2'b10) || (scl_drive_low !== 1'b1)) begin
            $display("[FAIL] ST_ADDR bit mid: cnt=%b rx=%b sh=%b sda=%b scl=%b",
                     cnt_en, rx_mode, shift_en, sda_mode, scl_drive_low);
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys);
        q_step    = 2'd1;
        bit_done  = 1'b1;
        byte_done = 1'b1;
        #1;
        if ((shift_en !== 1'b0) || (scl_drive_low !== 1'b0)) begin
            $display("[FAIL] ST_ADDR byte_done: sh=%b scl=%b", shift_en, scl_drive_low);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_ADDR_ACK

        // ST_ADDR_ACK: frame_sel=1 (Moore), sample_en=q2_start, rw_reg=0 & sda_sample=0 -> WRITE
        @(negedge clk_sys);
        clear_inputs;
        q2_start = 1'b1;
        #1;
        if ((frame_sel !== 1'b1) || (sample_en !== 1'b1) || (sda_mode !== 2'b00)) begin
            $display("[FAIL] ST_ADDR_ACK q2: fs=%b se=%b sda=%b", frame_sel, sample_en, sda_mode);
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys);
        clear_inputs;
        rw_reg     = 1'b0;
        sda_sample = 1'b0;
        bit_done   = 1'b1;
        #1;
        if ((load_en !== 1'b1) || (cnt_load !== 1'b1) || (ack_err_set !== 1'b0)) begin
            $display("[FAIL] enter_write: load=%b cnt_load=%b err=%b", load_en, cnt_load, ack_err_set);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_WRITE

        @(negedge clk_sys);
        clear_inputs;
        bit_done  = 1'b1;
        byte_done = 1'b1;
        #1;
        if ((cnt_en !== 1'b1) || (sda_mode !== 2'b10) || (shift_en !== 1'b0)) begin
            $display("[FAIL] ST_WRITE byte_done");
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_WRITE_ACK

        // ST_WRITE_ACK dengan NACK (sda_sample=1)
        @(negedge clk_sys);
        clear_inputs;
        q2_start = 1'b1;
        #1;
        if (sample_en !== 1'b1) begin
            $display("[FAIL] ST_WRITE_ACK q2: sample_en=%b", sample_en);
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys);
        clear_inputs;
        sda_sample = 1'b1;
        bit_done   = 1'b1;
        #1;
        if (ack_err_set !== 1'b1) begin
            $display("[FAIL] ST_WRITE_ACK NACK: ack_err_set=%b", ack_err_set);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_STOP

        // Cek gelombang ST_STOP q_step 0..3
        for (q = 0; q < 4; q = q + 1) begin
            @(negedge clk_sys);
            clear_inputs;
            q_step = q[1:0];
            #1;
            if ((timer_en !== 1'b1) ||
                (scl_drive_low !== (q == 0)) ||
                (sda_mode !== ((q != 3) ? 2'b01 : 2'b00))) begin
                $display("[FAIL] ST_STOP q=%0d: t=%b scl=%b sda=%b", q, timer_en, scl_drive_low, sda_mode);
                err_cnt = err_cnt + 1;
            end
        end
        @(negedge clk_sys);
        bit_done = 1'b1;
        #1;
        if (done_set !== 1'b1) begin
            $display("[FAIL] ST_STOP exit: done_set=%b", done_set);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_IDLE
        $display("[PASS] Jalur Write penuh + Data NACK + ST_START/ST_STOP");

        // 3. Jalur Read penuh (rw_reg=1)
        @(negedge clk_sys); clear_inputs; start_pulse = 1'b1; @(posedge clk_sys); #1; // ST_START
        @(negedge clk_sys); clear_inputs; bit_done = 1'b1; @(posedge clk_sys); #1;    // ST_ADDR
        @(negedge clk_sys); clear_inputs; bit_done = 1'b1; byte_done = 1'b1; @(posedge clk_sys); #1; // ST_ADDR_ACK
        @(negedge clk_sys);
        clear_inputs;
        rw_reg     = 1'b1;
        sda_sample = 1'b0;
        bit_done   = 1'b1;
        #1;
        if ((load_en !== 1'b0) || (cnt_load !== 1'b1) || (ack_err_set !== 1'b0)) begin
            $display("[FAIL] enter_read: load=%b cnt_load=%b err=%b", load_en, cnt_load, ack_err_set);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_READ

        @(negedge clk_sys);
        clear_inputs;
        q2_start = 1'b1;
        bit_done = 1'b1;
        #1;
        if ((cnt_en !== 1'b1) || (rx_mode !== 1'b1) || (sample_en !== 1'b1) ||
            (shift_en !== 1'b1) || (rx_capture_en !== 1'b0) || (sda_mode !== 2'b00)) begin
            $display("[FAIL] ST_READ mid-byte");
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys);
        clear_inputs;
        bit_done  = 1'b1;
        byte_done = 1'b1;
        #1;
        if ((shift_en !== 1'b0) || (rx_capture_en !== 1'b1)) begin
            $display("[FAIL] ST_READ byte_done: sh=%b cap=%b", shift_en, rx_capture_en);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_READ_NACK

        @(negedge clk_sys);
        clear_inputs;
        q_step     = 2'd3;
        bit_done   = 1'b1;
        sda_sample = 1'b1;
        #1;
        if ((sda_mode !== 2'b00) || (scl_drive_low !== 1'b1) || (ack_err_set !== 1'b0)) begin
            $display("[FAIL] ST_READ_NACK: sda=%b scl=%b err=%b", sda_mode, scl_drive_low, ack_err_set);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // ST_STOP
        @(negedge clk_sys); clear_inputs; bit_done = 1'b1; @(posedge clk_sys); #1; // ST_IDLE
        $display("[PASS] Jalur Read penuh + ST_READ_NACK");

        // 4. Jalur Address NACK -> langsung ST_STOP
        @(negedge clk_sys); clear_inputs; start_pulse = 1'b1; @(posedge clk_sys); #1;
        @(negedge clk_sys); clear_inputs; bit_done = 1'b1; @(posedge clk_sys); #1;
        @(negedge clk_sys); clear_inputs; bit_done = 1'b1; byte_done = 1'b1; @(posedge clk_sys); #1;
        @(negedge clk_sys);
        clear_inputs;
        rw_reg     = 1'b0;
        sda_sample = 1'b1;
        bit_done   = 1'b1;
        #1;
        if ((ack_err_set !== 1'b1) || (load_en !== 1'b0) || (cnt_load !== 1'b0)) begin
            $display("[FAIL] Addr NACK: err=%b load=%b cnt_load=%b", ack_err_set, load_en, cnt_load);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1; // harus langsung ST_STOP
        @(negedge clk_sys);
        clear_inputs;
        q_step = 2'd0;
        #1;
        if ((scl_drive_low !== 1'b1) || (sda_mode !== 2'b01)) begin
            $display("[FAIL] Addr NACK tidak masuk ST_STOP");
            err_cnt = err_cnt + 1;
        end
        @(negedge clk_sys); bit_done = 1'b1; @(posedge clk_sys); #1; // ST_IDLE
        $display("[PASS] Jalur Address NACK langsung ke ST_STOP");

        // 5. Uji state ilegal 4'd9..4'd15 dengan seluruh pemicu aktif & variasi q_step (0 dan 3)
        for (val = 9; val <= 15; val = val + 1) begin
            for (q = 0; q <= 3; q = q + 3) begin
                @(negedge clk_sys);
                rst         = 1'b0;
                start_pulse = 1'b1;
                sda_sync_1  = 1'b1;
                rw_reg      = 1'b1;
                q_step      = q[1:0];
                q2_start    = 1'b1;
                bit_done    = 1'b1;
                byte_done   = 1'b1;
                sda_sample  = 1'b1;
                force uut.state = val[3:0];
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
                @(posedge clk_sys); #1;
                if (uut.state !== 4'd0) begin
                    $display("[FAIL] Illegal state %0d q=%0d: tidak kembali ke ST_IDLE (got %0d)", val, q, uut.state);
                    err_cnt = err_cnt + 1;
                end
            end
        end
        if (err_cnt == 0) begin
            $display("[PASS] Seluruh state ilegal 4'd9..4'd15 (q=0,3) -> 14 output=0 & kembali ST_IDLE");
        end

        if (err_cnt == 0) begin
            $display("RESULT: tb_i2c_ctrl_fsm PASS (0 error)");
        end else begin
            $display("RESULT: tb_i2c_ctrl_fsm FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
