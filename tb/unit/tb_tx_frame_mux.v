`timescale 1ns / 1ps

module tb_tx_frame_mux;

    // Port resmi DUT saja agar waveform bersih
    reg        frame_sel;
    reg  [6:0] addr_reg;
    reg        rw_reg;
    reg  [7:0] tx_data_reg;
    wire [7:0] frame_mux;

    tx_frame_mux uut (
        .frame_sel   (frame_sel),
        .addr_reg    (addr_reg),
        .rw_reg      (rw_reg),
        .tx_data_reg (tx_data_reg),
        .frame_mux   (frame_mux)
    );

    initial begin : test_seq
        integer err_cnt;
        err_cnt = 0;

        // 1. frame_sel=0, rw_reg=0 -> {addr_reg, 1'b0} (abaikan tx_data_reg)
        frame_sel   = 1'b0;
        addr_reg    = 7'h50;
        rw_reg      = 1'b0;
        tx_data_reg = 8'hA5;
        #10;
        if (frame_mux !== 8'hA0) begin
            $display("[FAIL] sel=0 rw=0: got %h (harap A0)", frame_mux);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] sel=0 rw=0 -> %h", frame_mux);
        end

        // 2. frame_sel=0, rw_reg=1 -> {addr_reg, 1'b1}
        rw_reg      = 1'b1;
        tx_data_reg = 8'h3C;
        #10;
        if (frame_mux !== 8'hA1) begin
            $display("[FAIL] sel=0 rw=1: got %h (harap A1)", frame_mux);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] sel=0 rw=1 -> %h", frame_mux);
        end

        // 3. frame_sel=1 -> tx_data_reg (abaikan perubahan addr_reg/rw_reg)
        frame_sel = 1'b1;
        addr_reg  = 7'h68;
        rw_reg    = 1'b0;
        #10;
        if (frame_mux !== 8'h3C) begin
            $display("[FAIL] sel=1 data=3C: got %h (harap 3C)", frame_mux);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] sel=1 data=3C -> %h", frame_mux);
        end

        // 4. Perubahan tx_data_reg saat sel=1 langsung terpropagasi
        tx_data_reg = 8'hFF;
        #10;
        if (frame_mux !== 8'hFF) begin
            $display("[FAIL] sel=1 data=FF: got %h (harap FF)", frame_mux);
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] sel=1 data=FF -> %h", frame_mux);
        end

        if (err_cnt == 0) begin
            $display("RESULT: tb_tx_frame_mux PASS (0 error)");
        end else begin
            $display("RESULT: tb_tx_frame_mux FAIL (%0d error)", err_cnt);
        end
        $finish;
    end

endmodule
