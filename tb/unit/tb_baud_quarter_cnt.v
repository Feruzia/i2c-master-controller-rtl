`timescale 1ns / 1ps

module tb_baud_quarter_cnt;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg        timer_en;
    wire [1:0] q_step;
    wire       q2_start;
    wire       bit_done;

    baud_quarter_cnt uut (
        .clk_sys  (clk_sys),
        .rst      (rst),
        .timer_en (timer_en),
        .q_step   (q_step),
        .q2_start (q2_start),
        .bit_done (bit_done)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        integer cyc;
        reg [1:0] exp_q;
        reg       exp_q2;
        reg       exp_bd;
        err_cnt = 0;

        // 1. Reset prioritas di atas timer_en = 1
        rst      = 1'b1;
        timer_en = 1'b1;
        @(posedge clk_sys); #1;
        if ((q_step !== 2'd0) || (q2_start !== 1'b0) || (bit_done !== 1'b0)) begin
            $display("[FAIL] Reset: q=%0d q2=%b bd=%b", q_step, q2_start, bit_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset prioritas mengalahkan timer_en=1");
        end

        // 2. Lepas reset saat timer_en = 0 -> tahan di 0
        @(negedge clk_sys);
        rst      = 1'b0;
        timer_en = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if ((q_step !== 2'd0) || (q2_start !== 1'b0) || (bit_done !== 1'b0)) begin
            $display("[FAIL] Idle hold: q=%0d q2=%b bd=%b", q_step, q2_start, bit_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Idle hold saat timer_en=0");
        end

        // 3. Sweep penuh 100 siklus (0..99) + cek rollover di siklus 100
        @(negedge clk_sys);
        timer_en = 1'b1;
        for (cyc = 0; cyc < 105; cyc = cyc + 1) begin
            #1;
            exp_q  = (cyc % 100) / 25;
            exp_q2 = ((cyc % 100) == 50);
            exp_bd = ((cyc % 100) == 99);
            if ((q_step !== exp_q) || (q2_start !== exp_q2) || (bit_done !== exp_bd)) begin
                $display("[FAIL] cyc=%0d: got q=%0d q2=%b bd=%b, harap q=%0d q2=%b bd=%b",
                         cyc, q_step, q2_start, bit_done, exp_q, exp_q2, exp_bd);
                err_cnt = err_cnt + 1;
            end
            @(posedge clk_sys);
            @(negedge clk_sys);
        end
        if (err_cnt == 0) begin
            $display("[PASS] Sweep 0..104: q2_start@50, bit_done@99, rollover@100");
        end

        // 4. Cek q2_start langsung turun kombinasional saat timer_en = 0
        // Saat ini berada di cyc=105 (offset 5). Majukan ke offset 50.
        for (cyc = 5; cyc < 50; cyc = cyc + 1) begin
            @(posedge clk_sys);
            @(negedge clk_sys);
        end
        #1;
        if (q2_start !== 1'b1) begin
            $display("[FAIL] Pre-check q2_start@50: q2=%b (harap 1)", q2_start);
            err_cnt = err_cnt + 1;
        end
        timer_en = 1'b0;
        #1;
        if (q2_start !== 1'b0) begin
            $display("[FAIL] Comb drop q2_start saat timer_en=0: q2=%b (harap 0)", q2_start);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] q2_start langsung turun kombinasional saat timer_en=0");
        end

        // Pada posedge berikutnya, clk_cnt & q_step kembali 0
        @(posedge clk_sys); #1;
        if (q_step !== 2'd0) begin
            $display("[FAIL] Clear q_step saat timer_en=0: q=%0d (harap 0)", q_step);
            err_cnt = err_cnt + 1;
        end

        // 5. Cek bit_done langsung turun kombinasional saat timer_en = 0
        @(negedge clk_sys);
        timer_en = 1'b1;
        for (cyc = 0; cyc < 99; cyc = cyc + 1) begin
            @(posedge clk_sys);
            @(negedge clk_sys);
        end
        #1;
        if (bit_done !== 1'b1) begin
            $display("[FAIL] Pre-check bit_done@99: bd=%b (harap 1)", bit_done);
            err_cnt = err_cnt + 1;
        end
        timer_en = 1'b0;
        #1;
        if (bit_done !== 1'b0) begin
            $display("[FAIL] Comb drop bit_done saat timer_en=0: bd=%b (harap 0)", bit_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] bit_done langsung turun kombinasional saat timer_en=0");
        end

        // 6. Pastikan counter benar-benar mulai dari 0 lagi setelah re-enable
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        timer_en = 1'b1;
        for (cyc = 0; cyc < 50; cyc = cyc + 1) begin
            @(posedge clk_sys);
            @(negedge clk_sys);
        end
        #1;
        if (q2_start !== 1'b1) begin
            $display("[FAIL] Restart dari 0 -> q2_start@50 gagal: q=%0d q2=%b", q_step, q2_start);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Restart dari 0 pasca timer_en=0 -> q2_start@50 akurat");
        end

        // 7. Reset sinkron di tengah operasi (saat q_step=2, timer_en=1) -> kembali ke 0
        @(posedge clk_sys);
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if ((q_step !== 2'd0) || (q2_start !== 1'b0) || (bit_done !== 1'b0)) begin
            $display("[FAIL] Sync reset mid-run: q=%0d q2=%b bd=%b (harap 0,0,0)", q_step, q2_start, bit_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> q_step=0, clk_cnt=0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_baud_quarter_cnt PASS (0 error)");
        end else begin
            $display("RESULT: tb_baud_quarter_cnt FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
