`timescale 1ns / 1ps

module tb_rx_data_latch;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg        rx_capture_en;
    reg  [6:0] shift_reg_low;
    reg        sda_sample;
    wire [7:0] rx_data;

    rx_data_latch uut (
        .clk_sys       (clk_sys),
        .rst           (rst),
        .rx_capture_en (rx_capture_en),
        .shift_reg_low (shift_reg_low),
        .sda_sample    (sda_sample),
        .rx_data       (rx_data)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas di atas rx_capture_en=1
        rst           = 1'b1;
        rx_capture_en = 1'b1;
        shift_reg_low = 7'b1100101;
        sda_sample    = 1'b1;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'h00) begin
            $display("[FAIL] Reset priority: got %h (harap 00)", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 00");
        end

        // 2. Lepas reset saat rx_capture_en=0 -> tahan 00
        @(negedge clk_sys);
        rst           = 1'b0;
        rx_capture_en = 1'b0;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'h00) begin
            $display("[FAIL] Hold saat rx_capture_en=0: got %h", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Hold saat rx_capture_en=0");
        end

        // 3. Tangkap {7'b1100101, 1'b0} = 8'hCA (sda_sample di bit [0])
        @(negedge clk_sys);
        rx_capture_en = 1'b1;
        shift_reg_low = 7'b1100101;
        sda_sample    = 1'b0;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'hCA) begin
            $display("[FAIL] Capture CA: got %h (harap CA)", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Capture {1100101, 0} -> CA");
        end

        // 4. Retensi saat rx_capture_en=0 & masukan berubah
        @(negedge clk_sys);
        rx_capture_en = 1'b0;
        shift_reg_low = 7'b0011010;
        sda_sample    = 1'b1;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'hCA) begin
            $display("[FAIL] Retention: got %h (harap CA)", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Retention saat rx_capture_en=0");
        end

        // 5. Tangkap {7'b0011010, 1'b1} = 8'h35 (sda_sample di bit [0])
        @(negedge clk_sys);
        rx_capture_en = 1'b1;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'h35) begin
            $display("[FAIL] Capture 35: got %h (harap 35)", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Capture {0011010, 1} -> 35");
        end

        // 6. Reset sinkron mid-run -> 00
        @(negedge clk_sys);
        rx_capture_en = 1'b0;
        rst           = 1'b1;
        @(posedge clk_sys); #1;
        if (rx_data !== 8'h00) begin
            $display("[FAIL] Sync reset mid-run: got %h (harap 00)", rx_data);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 00");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_rx_data_latch PASS (0 error)");
        end else begin
            $display("RESULT: tb_rx_data_latch FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
