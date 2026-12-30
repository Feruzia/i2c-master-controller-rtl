`timescale 1ns / 1ps

module tb_sda_sampler;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  sample_en;
    reg  sda_sync_1;
    wire sda_sample;

    sda_sampler uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .sample_en  (sample_en),
        .sda_sync_1 (sda_sync_1),
        .sda_sample (sda_sample)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas ke 1'b1 meski sample_en=1 & sda_sync_1=0
        rst        = 1'b1;
        sample_en  = 1'b1;
        sda_sync_1 = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b1) begin
            $display("[FAIL] Reset priority: got %b (harap 1)", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 1");
        end

        // 2. Lepas reset dengan sample_en=0 -> tahan 1 walau sda_sync_1=0
        @(negedge clk_sys);
        rst        = 1'b0;
        sample_en  = 1'b0;
        sda_sync_1 = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b1) begin
            $display("[FAIL] Hold 1 saat sample_en=0: got %b", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Hold 1 saat sample_en=0");
        end

        // 3. Cuplik nilai 0
        @(negedge clk_sys);
        sample_en  = 1'b1;
        sda_sync_1 = 1'b0;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b0) begin
            $display("[FAIL] Sample 0: got %b", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sample 0");
        end

        // 4. Tahan nilai 0 saat sda_sync_1 berubah ke 1 dan sample_en=0
        @(negedge clk_sys);
        sample_en  = 1'b0;
        sda_sync_1 = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b0) begin
            $display("[FAIL] Hold 0 saat sample_en=0: got %b", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Hold 0 saat sample_en=0");
        end

        // 5. Cuplik nilai 1
        @(negedge clk_sys);
        sample_en  = 1'b1;
        sda_sync_1 = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b1) begin
            $display("[FAIL] Sample 1: got %b", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sample 1");
        end

        // 6. Kembali ke 0 lalu reset sinkron -> wajib 1
        @(negedge clk_sys);
        sda_sync_1 = 1'b0;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        sample_en = 1'b0;
        rst       = 1'b1;
        @(posedge clk_sys); #1;
        if (sda_sample !== 1'b1) begin
            $display("[FAIL] Sync reset mid-run: got %b (harap 1)", sda_sample);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 1");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_sda_sampler PASS (0 error)");
        end else begin
            $display("RESULT: tb_sda_sampler FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
