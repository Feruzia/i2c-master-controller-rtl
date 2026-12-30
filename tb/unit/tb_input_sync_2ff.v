`timescale 1ns / 1ps

module tb_input_sync_2ff;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  sda_in;
    wire sda_sync_1;

    input_sync_2ff uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sda_in     (sda_in),
        .sda_sync_1 (sda_sync_1)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset sinkron ke 1'b1 walau sda_in = 0
        rst    = 1'b1;
        sda_in = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b1) begin
            $display("[FAIL] Reset value: sda_sync_1=%b (harap 1)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset value: sda_sync_1=1 (meski sda_in=0)");
        end

        // 2. Lepas reset saat sda_in = 1 (bus idle)
        @(negedge clk_sys);
        sda_in = 1'b1;
        rst    = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b1) begin
            $display("[FAIL] Post-reset idle: sda_sync_1=%b (harap 1)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end

        // 3. Transisi asinkron 1 -> 0: wajib butuh tepat 2 posedge clk_sys
        #20;
        sda_in = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b1) begin
            $display("[FAIL] Fall edge +1 siklus: sda_sync_1=%b (harap masih 1)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b0) begin
            $display("[FAIL] Fall edge +2 siklus: sda_sync_1=%b (harap 0)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Latensi 1->0 tepat 2 siklus clk_sys");
        end

        // 4. Transisi asinkron 0 -> 1: wajib butuh tepat 2 posedge clk_sys
        #30;
        sda_in = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b0) begin
            $display("[FAIL] Rise edge +1 siklus: sda_sync_1=%b (harap masih 0)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b1) begin
            $display("[FAIL] Rise edge +2 siklus: sda_sync_1=%b (harap 1)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Latensi 0->1 tepat 2 siklus clk_sys");
        end

        // 5. Tarik sda_in = 0 sampai sda_sync_1 = 0, lalu reset sinkron -> wajib 1
        @(negedge clk_sys);
        sda_in = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_sync_1 !== 1'b1) begin
            $display("[FAIL] Sync reset mid-run: sda_sync_1=%b (harap 1)", sda_sync_1);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run: sda_sync_1=1");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_input_sync_2ff PASS (0 error)");
        end else begin
            $display("RESULT: tb_input_sync_2ff FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
