`timescale 1ns / 1ps

module tb_bit_byte_cnt;

    // Port resmi DUT saja agar waveform bersih
    reg  clk_sys;
    reg  rst;
    reg  cnt_load;
    reg  cnt_en;
    reg  bit_done;
    wire byte_done;

    bit_byte_cnt uut (
        .clk_sys   (clk_sys),
        .rst       (rst),
        .cnt_load  (cnt_load),
        .cnt_en    (cnt_en),
        .bit_done  (bit_done),
        .byte_done (byte_done)
    );

    // Clock sistem 10 MHz (periode 100 ns)
    initial begin
        clk_sys = 1'b0;
        forever #50 clk_sys = ~clk_sys;
    end

    initial begin : test_seq
        integer err_cnt;
        integer i;
        err_cnt = 0;

        // 1. Reset -> bit_cnt = 7, byte_done = 0
        rst      = 1'b1;
        cnt_load = 1'b0;
        cnt_en   = 1'b1;
        bit_done = 1'b1;
        @(posedge clk_sys); #1;
        if (byte_done !== 1'b0) begin
            $display("[FAIL] Reset: byte_done=%b (harap 0)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reset: bit_cnt=7, byte_done=0");
        end

        // 2. Lepas reset, kirim 7 pulsa bit_done pertama (sinkron posedge seperti baud_quarter_cnt)
        @(posedge clk_sys);
        rst      <= 1'b0;
        cnt_en   <= 1'b1;
        bit_done <= 1'b0;
        for (i = 0; i < 7; i = i + 1) begin
            @(posedge clk_sys);
            bit_done <= 1'b1;
            #1;
            if (byte_done !== 1'b0) begin
                $display("[FAIL] Pulsa %0d (sebelum bit 0): byte_done=%b (harap 0)", i+1, byte_done);
                err_cnt = err_cnt + 1;
            end
            @(posedge clk_sys);
            bit_done <= 1'b0;
            #1;
            if (byte_done !== 1'b0) begin
                $display("[FAIL] Pulsa %0d (spurious setelah decrement): byte_done=%b (harap 0)", i+1, byte_done);
                err_cnt = err_cnt + 1;
            end
        end
        $display("[PASS] 7 pulsa pertama (7..1): byte_done=0");

        // 3. Pulsa bit_done ke-8 (di bit_cnt=0): byte_done wajib 1
        @(posedge clk_sys);
        bit_done <= 1'b1;
        #1;
        if (byte_done !== 1'b1) begin
            $display("[FAIL] Pulsa ke-8 (bit 0): byte_done=%b (harap 1)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Pulsa ke-8 (bit 0): byte_done=1");
        end

        // 4. Tahan di 0 tanpa underflow ke 7 (setelah posedge, byte_done tetap 1 saat bit_done=1 & cnt_en=1)
        @(posedge clk_sys); #1;
        if (byte_done !== 1'b1) begin
            $display("[FAIL] Hold at 0 (no underflow): byte_done=%b (harap 1)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Tidak underflow di 0");
        end

        // 5. Gating wajib: cnt_en=0 harus langsung mematikan byte_done walau bit_cnt=0 & bit_done=1
        @(negedge clk_sys);
        cnt_en = 1'b0;
        #1;
        if (byte_done !== 1'b0) begin
            $display("[FAIL] Gating cnt_en=0: byte_done=%b (harap 0)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Gating cnt_en=0 -> byte_done=0 (tidak spurious di state ACK)");
        end

        // 6. cnt_load=1 memuat ulang ke 7 (butuh 8 pulsa lagi untuk byte_done=1)
        @(posedge clk_sys);
        bit_done <= 1'b0;
        cnt_load <= 1'b1;
        @(posedge clk_sys);
        cnt_load <= 1'b0;
        cnt_en   <= 1'b1;
        for (i = 0; i < 7; i = i + 1) begin
            @(posedge clk_sys);
            bit_done <= 1'b1;
            #1;
            if (byte_done !== 1'b0) begin
                $display("[FAIL] Post-reload pulsa %0d: byte_done=%b (harap 0)", i+1, byte_done);
                err_cnt = err_cnt + 1;
            end
            @(posedge clk_sys);
            bit_done <= 1'b0;
            #1;
            if (byte_done !== 1'b0) begin
                $display("[FAIL] Post-reload pulsa %0d (spurious setelah decrement): byte_done=%b (harap 0)", i+1, byte_done);
                err_cnt = err_cnt + 1;
            end
        end
        @(posedge clk_sys);
        bit_done <= 1'b1;
        #1;
        if (byte_done !== 1'b1) begin
            $display("[FAIL] Post-reload pulsa ke-8: byte_done=%b (harap 1)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Reload via cnt_load=1 kembali butuh 8 pulsa");
        end

        // 7. Reset sinkron mengembalikan ke 7 sehingga byte_done=0
        @(negedge clk_sys);
        rst = 1'b1;
        @(posedge clk_sys); #1;
        if (byte_done !== 1'b0) begin
            $display("[FAIL] Sync reset mid-run: byte_done=%b (harap 0)", byte_done);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Sync reset mid-run -> bit_cnt=7, byte_done=0");
        end
        #99;

        if (err_cnt == 0) begin
            $display("RESULT: tb_bit_byte_cnt PASS (0 error)");
        end else begin
            $display("RESULT: tb_bit_byte_cnt FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
