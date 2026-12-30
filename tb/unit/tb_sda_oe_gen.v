`timescale 1ns / 1ps

module tb_sda_oe_gen;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg  [1:0] sda_mode;
    reg        shift_msb;
    wire       sda_oe;

    sda_oe_gen uut (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .sda_mode  (sda_mode),
        .shift_msb (shift_msb),
        .sda_oe    (sda_oe)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas ke 1'b0 meski sda_mode = 2'b01 (DRIVE_LOW)
        rst       = 1'b1;
        sda_mode  = 2'b01;
        shift_msb = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Reset priority: sda_oe=%b (harap 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 0");
        end

        // 2. Mode 2'b01 (DRIVE_LOW) -> registered +1 siklus
        @(negedge clk_sys);
        rst      = 1'b0;
        sda_mode = 2'b01;
        #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Before posedge (2'b01): sda_oe=%b (harap masih 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b1) begin
            $display("[FAIL] Mode 2'b01: sda_oe=%b (harap 1)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Mode 2'b01 (DRIVE_LOW) -> 1 (registered +1 siklus)");
        end

        // 3. Mode 2'b00 (RELEASE) -> 0
        @(negedge clk_sys);
        sda_mode = 2'b00;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Mode 2'b00: sda_oe=%b (harap 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Mode 2'b00 (RELEASE) -> 0");
        end

        // 4. Mode 2'b10 (SHIFT_MSB) dengan shift_msb = 0 -> ~0 = 1
        @(negedge clk_sys);
        sda_mode  = 2'b10;
        shift_msb = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b1) begin
            $display("[FAIL] Mode 2'b10 msb=0: sda_oe=%b (harap 1)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Mode 2'b10 msb=0 -> 1");
        end

        // 5. Mode 2'b10 (SHIFT_MSB) dengan shift_msb = 1 -> ~1 = 0
        @(negedge clk_sys);
        shift_msb = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Mode 2'b10 msb=1: sda_oe=%b (harap 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Mode 2'b10 msb=1 -> 0");
        end

        // 6. Mode 2'b11 (default/ilegal) -> harus aman melepas bus (0)
        @(negedge clk_sys);
        sda_mode = 2'b01;
        @(posedge clk_sys); #1; // naikkan ke 1 dulu
        @(negedge clk_sys);
        sda_mode = 2'b11;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Mode 2'b11 (default): sda_oe=%b (harap 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Mode 2'b11 (default) -> 0 (aman lepas bus)");
        end

        // 7. Sync reset mid-run
        @(negedge clk_sys);
        sda_mode = 2'b01;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_oe !== 1'b0) begin
            $display("[FAIL] Sync reset mid-run: sda_oe=%b (harap 0)", sda_oe);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_sda_oe_gen PASS (0 error)");
        end else begin
            $display("RESULT: tb_sda_oe_gen FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
