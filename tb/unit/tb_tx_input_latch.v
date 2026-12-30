`timescale 1ns / 1ps

module tb_tx_input_latch;

    // Port resmi DUT saja agar waveform bersih
    reg        clk_sys;
    reg        rst;
    reg        latch_en;
    reg  [6:0] addr;
    reg        rw;
    reg  [7:0] tx_data;
    wire [6:0] addr_reg;
    wire       rw_reg;
    wire [7:0] tx_data_reg;

    tx_input_latch uut (
        .clk_sys     (clk_sys),
        .rst         (rst),
        .latch_en    (latch_en),
        .addr        (addr),
        .rw          (rw),
        .tx_data     (tx_data),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. Reset prioritas di atas latch_en = 1
        rst      = 1'b1;
        latch_en = 1'b1;
        addr     = 7'h50;
        rw       = 1'b1;
        tx_data  = 8'hA5;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'd0) || (rw_reg !== 1'b0) || (tx_data_reg !== 8'd0)) begin
            $display("[FAIL] Reset priority: got (%h,%b,%h)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset priority mengalahkan latch_en=1");
        end

        // 2. Lepas reset dengan latch_en = 0 -> output tetap 0 walau input berubah
        @(negedge clk_sys);
        rst      = 1'b0;
        latch_en = 1'b0;
        addr     = 7'h50;
        rw       = 1'b0;
        tx_data  = 8'hA5;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'd0) || (rw_reg !== 1'b0) || (tx_data_reg !== 8'd0)) begin
            $display("[FAIL] Hold saat latch_en=0: got (%h,%b,%h)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Hold saat latch_en=0");
        end

        // 3. Pulsa latch_en = 1 selama 1 siklus -> kunci (0x50, 0, 0xA5)
        @(negedge clk_sys);
        latch_en = 1'b1;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'h50) || (rw_reg !== 1'b0) || (tx_data_reg !== 8'hA5)) begin
            $display("[FAIL] Latch #1: got (%h,%b,%h) harap (50,0,a5)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Latch #1: (50,0,a5)");
        end

        // 4. Ubah input saat latch_en = 0 -> register harus tetap menahan (0x50, 0, 0xA5)
        @(negedge clk_sys);
        latch_en = 1'b0;
        addr     = 7'h68;
        rw       = 1'b1;
        tx_data  = 8'h3C;
        @(posedge clk_sys); #1;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'h50) || (rw_reg !== 1'b0) || (tx_data_reg !== 8'hA5)) begin
            $display("[FAIL] Retention: got (%h,%b,%h) harap (50,0,a5)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Retention saat masukan berubah");
        end

        // 5. Pulsa latch_en = 1 kedua -> kunci nilai baru (0x68, 1, 0x3C)
        @(negedge clk_sys);
        latch_en = 1'b1;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'h68) || (rw_reg !== 1'b1) || (tx_data_reg !== 8'h3C)) begin
            $display("[FAIL] Latch #2: got (%h,%b,%h) harap (68,1,3c)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Latch #2: (68,1,3c)");
        end

        // 6. Reset sinkron di tengah operasi
        @(negedge clk_sys);
        latch_en = 1'b0;
        rst      = 1'b1;
        @(posedge clk_sys); #1;
        if ((addr_reg !== 7'd0) || (rw_reg !== 1'b0) || (tx_data_reg !== 8'd0)) begin
            $display("[FAIL] Sync reset mid-run: got (%h,%b,%h)", addr_reg, rw_reg, tx_data_reg);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> 0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_tx_input_latch PASS (0 error)");
        end else begin
            $display("RESULT: tb_tx_input_latch FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
