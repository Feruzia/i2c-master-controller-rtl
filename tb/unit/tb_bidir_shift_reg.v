`timescale 1ns / 1ps

module tb_bidir_shift_reg;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg        load_en;
    reg        shift_en;
    reg        rx_mode;
    reg  [7:0] frame_mux;
    reg        sda_sample;
    wire [7:0] shift_reg;

    bidir_shift_reg uut (
        .clk_sys    (clk_sys),
        .rst        (rst),
        .load_en    (load_en),
        .shift_en   (shift_en),
        .rx_mode    (rx_mode),
        .frame_mux  (frame_mux),
        .sda_sample (sda_sample),
        .shift_reg  (shift_reg)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        integer i;
        reg [6:0] rx_bits;
        err_cnt = 0;

        // 1. Reset prioritas di atas load_en & shift_en
        rst        = 1'b1;
        load_en    = 1'b1;
        shift_en   = 1'b1;
        rx_mode    = 1'b1;
        frame_mux  = 8'hA5;
        sda_sample = 1'b1;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'h00) begin
            $display("[FAIL] Reset priority: got %h (harap 00)", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority -> 00");
        end

        // 2. Parallel load (load_en=1, shift_en=0)
        @(negedge clk_sys);
        rst      = 1'b0;
        load_en  = 1'b1;
        shift_en = 1'b0;
        rx_mode  = 1'b0;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'hA5) begin
            $display("[FAIL] Load 8'hA5: got %h", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Load 8'hA5");
        end

        // 3. Prioritas load_en > shift_en saat aktif bersamaan
        @(negedge clk_sys);
        load_en   = 1'b1;
        shift_en  = 1'b1;
        frame_mux = 8'h3C;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'h3C) begin
            $display("[FAIL] Priority load_en > shift_en: got %h (harap 3C)", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Priority load_en > shift_en -> 3C");
        end

        // 4. Shift TX (rx_mode=0 -> geser masuk 1'b0 meski sda_sample=1)
        @(negedge clk_sys);
        load_en    = 1'b0;
        shift_en   = 1'b1;
        rx_mode    = 1'b0;
        sda_sample = 1'b1;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'h78) begin
            $display("[FAIL] TX shift #1: got %h (harap 78)", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] TX shift #1 (LSB diisi 0 meski sda_sample=1) -> 78");
        end

        // 5. Hold saat load_en=0 & shift_en=0
        @(negedge clk_sys);
        shift_en = 1'b0;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'h78) begin
            $display("[FAIL] Hold: got %h (harap 78)", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Hold saat load_en=0 & shift_en=0");
        end

        // 6. Shift RX 7 bit (D7..D1 dari byte 8'hC3 = 1100_0011 -> 7'b1100001)
        rx_bits = 7'b1100001;
        for (i = 6; i >= 0; i = i - 1) begin
            @(negedge clk_sys);
            shift_en   = 1'b1;
            rx_mode    = 1'b1;
            sda_sample = rx_bits[i];
            @(posedge clk_sys); #1;
        end
        if (shift_reg[6:0] !== 7'b1100001) begin
            $display("[FAIL] RX shift 7 bit: got %b (harap 1100001)", shift_reg[6:0]);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] RX shift 7 bit -> shift_reg[6:0]=1100001");
        end

        // 7. Reset sinkron mid-run
        @(negedge clk_sys);
        shift_en = 1'b0;
        rst      = 1'b1;
        @(posedge clk_sys); #1;
        if (shift_reg !== 8'h00) begin
            $display("[FAIL] Sync reset mid-run: got %h (harap 00)", shift_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 00");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_bidir_shift_reg PASS (0 error)");
        end else begin
            $display("RESULT: tb_bidir_shift_reg FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
