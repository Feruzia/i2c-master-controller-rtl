`timescale 1ns / 1ps

module tb_host_status_flags;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  latch_en;
    reg  done_set;
    reg  ack_err_set;
    wire busy;
    wire done;
    wire ack_error;

    host_status_flags uut (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .latch_en    (latch_en),
        .done_set    (done_set),
        .ack_err_set (ack_err_set),
        .busy        (busy),
        .done        (done),
        .ack_error   (ack_error)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas di atas semua strobe
        rst         = 1'b1;
        latch_en    = 1'b1;
        done_set    = 1'b1;
        ack_err_set = 1'b1;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b0) || (done !== 1'b0) || (ack_error !== 1'b0)) begin
            $display("[FAIL] Reset priority: b=%b d=%b e=%b", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 0,0,0");
        end

        // 2. latch_en menaikkan busy=1
        @(negedge clk_sys);
        rst         = 1'b0;
        latch_en    = 1'b1;
        done_set    = 1'b0;
        ack_err_set = 1'b0;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b1) || (done !== 1'b0) || (ack_error !== 1'b0)) begin
            $display("[FAIL] latch_en: b=%b d=%b e=%b", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] latch_en -> busy=1");
        end

        // 3. ack_err_set mengunci ack_error sticky
        @(negedge clk_sys);
        latch_en    = 1'b0;
        ack_err_set = 1'b1;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        ack_err_set = 1'b0;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b1) || (ack_error !== 1'b1)) begin
            $display("[FAIL] Sticky ack_error: b=%b e=%b", busy, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sticky ack_error bertahan 1");
        end

        // 4. Back-to-back: siklus N done_set=1 -> siklus N+1 done==1 & latch_en=1
        @(negedge clk_sys);
        done_set = 1'b1;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b0) || (done !== 1'b1) || (ack_error !== 1'b1)) begin
            $display("[FAIL] done_set cycle N: b=%b d=%b e=%b", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Siklus N: done=1, busy=0, ack_error tetap 1");
        end

        // Tepat saat done==1 (siklus N+1), picu latch_en=1 & done_set=0
        @(negedge clk_sys);
        done_set = 1'b0;
        latch_en = 1'b1;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b1) || (done !== 1'b0) || (ack_error !== 1'b0)) begin
            $display("[FAIL] Back-to-back cycle N+1: b=%b d=%b e=%b", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Back-to-back N+1: busy=1, done=0 (1 siklus), ack_error clear");
        end

        // 5. Uji prioritas simultan: latch_en > done_set (busy=1) dan latch_en > ack_err_set (ack_error=0)
        @(negedge clk_sys);
        latch_en    = 1'b0;
        done_set    = 1'b1;
        ack_err_set = 1'b1;
        @(posedge clk_sys); #1; // busy=0, done=1, ack_error=1

        @(negedge clk_sys);
        latch_en    = 1'b1;
        done_set    = 1'b1;
        ack_err_set = 1'b1;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b1) || (done !== 1'b1) || (ack_error !== 1'b0)) begin
            $display("[FAIL] Priority simultan: b=%b d=%b e=%b (harap 1,1,0)", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Priority: latch_en > done_set (busy=1), latch_en > ack_err_set (err=0), done independen");
        end

        // 6. Reset sinkron mid-run
        @(negedge clk_sys);
        latch_en    = 1'b0;
        done_set    = 1'b0;
        ack_err_set = 1'b0;
        rst         = 1'b1;
        @(posedge clk_sys); #1;
        if ((busy !== 1'b0) || (done !== 1'b0) || (ack_error !== 1'b0)) begin
            $display("[FAIL] Sync reset mid-run: b=%b d=%b e=%b", busy, done, ack_error);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 0,0,0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_host_status_flags PASS (0 error)");
        end else begin
            $display("RESULT: tb_host_status_flags FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
