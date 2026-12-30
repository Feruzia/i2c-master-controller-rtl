`timescale 1ns / 1ps

module tb_trigger_edge_detector;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  start;
    wire start_pulse;

    trigger_edge_detector uut (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .start       (start),
        .start_pulse (start_pulse)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset sinkron: start_d -> 0, start_pulse -> 0
        rst   = 1'b1;
        start = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (start_pulse !== 1'b0) begin
            $display("[FAIL] Reset idle: start_pulse=%b (harap 0)", start_pulse);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset idle: start_pulse=0");
        end

        // 2. Lepas reset saat start=0
        @(negedge clk_sys);
        rst = 1'b0;
        #1;
        if (start_pulse !== 1'b0) begin
            $display("[FAIL] Post-reset idle: start_pulse=%b (harap 0)", start_pulse);
            err_cnt = err_cnt + 1;
        end

        // 3. Rising edge start: respons kombinasional 0 siklus, lebar 1 siklus
        @(negedge clk_sys);
        start = 1'b1;
        #1;
        if (start_pulse !== 1'b1) begin
            $display("[FAIL] Rising edge (0-cycle): start_pulse=%b (harap 1)", start_pulse);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Rising edge (0-cycle): start_pulse=1");
        end

        // Setelah 1 posedge, start ditahan HIGH -> start_pulse harus kembali 0
        @(posedge clk_sys); #1;
        if (start_pulse !== 1'b0) begin
            $display("[FAIL] Strobe width >1 siklus: start_pulse=%b (harap 0)", start_pulse);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Strobe width tepat 1 siklus");
        end

        // Tahan HIGH 2 siklus tambahan
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (start_pulse !== 1'b0) begin
            $display("[FAIL] Held HIGH: start_pulse=%b (harap 0)", start_pulse);
            err_cnt = err_cnt + 1;
        end

        // 4. Turunkan start lalu naikkan lagi -> harus muncul strobe kedua
        @(negedge clk_sys);
        start = 1'b0;
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        start = 1'b1;
        #1;
        if (start_pulse !== 1'b1) begin
            $display("[FAIL] Second rising edge: start_pulse=%b (harap 1)", start_pulse);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Second rising edge: start_pulse=1");
        end

        // 5. Reset sinkron saat start=1 -> start_d kembali 0 sehingga start_pulse=1
        @(posedge clk_sys); #1;
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if (start_pulse !== 1'b1) begin
            $display("[FAIL] Sync reset (start_d=0 while start=1): start_pulse=%b (harap 1)", start_pulse);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mereset start_d ke 0");
        end

        // Turunkan start selama reset
        @(negedge clk_sys);
        start = 1'b0;
        @(posedge clk_sys); #1;
        if (start_pulse !== 1'b0) begin
            $display("[FAIL] Reset release check: start_pulse=%b (harap 0)", start_pulse);
            err_cnt = err_cnt + 1;
        end

        if (err_cnt == 0) begin
            $display("RESULT: tb_trigger_edge_detector PASS (0 error)");
        end else begin
            $display("RESULT: tb_trigger_edge_detector FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
