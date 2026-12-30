`timescale 1ns / 1ps

module tb_scl_oe_gen;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  scl_drive_low;
    wire scl_oe;

    scl_oe_gen uut (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .scl_drive_low (scl_drive_low),
        .scl_oe        (scl_oe)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas ke 1'b0 meski scl_drive_low=1
        rst           = 1'b1;
        scl_drive_low = 1'b1;
        @(posedge clk_sys); #1;
        if (scl_oe !== 1'b0) begin
            $display("[FAIL] Reset priority: scl_oe=%b (harap 0)", scl_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 0");
        end

        // 2. Registered +1 siklus pada transisi 0 -> 1
        @(negedge clk_sys);
        rst           = 1'b0;
        scl_drive_low = 1'b1;
        #1;
        if (scl_oe !== 1'b0) begin
            $display("[FAIL] Before posedge (0->1): scl_oe=%b (harap masih 0)", scl_oe);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (scl_oe !== 1'b1) begin
            $display("[FAIL] After posedge (0->1): scl_oe=%b (harap 1)", scl_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Registered +1 siklus (0->1)");
        end

        // 3. Registered +1 siklus pada transisi 1 -> 0
        @(negedge clk_sys);
        scl_drive_low = 1'b0;
        #1;
        if (scl_oe !== 1'b1) begin
            $display("[FAIL] Before posedge (1->0): scl_oe=%b (harap masih 1)", scl_oe);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (scl_oe !== 1'b0) begin
            $display("[FAIL] After posedge (1->0): scl_oe=%b (harap 0)", scl_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Registered +1 siklus (1->0)");
        end

        // 4. Sync reset saat scl_oe=1
        @(negedge clk_sys);
        scl_drive_low = 1'b1;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if (scl_oe !== 1'b0) begin
            $display("[FAIL] Sync reset mid-run: scl_oe=%b (harap 0)", scl_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_scl_oe_gen PASS (0 error)");
        end else begin
            $display("RESULT: tb_scl_oe_gen FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
