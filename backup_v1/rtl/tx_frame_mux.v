`timescale 1ns / 1ps

module tx_frame_mux (
    input  wire [3:0] state,       // Status FSM saat ini
    input  wire [6:0] addr_reg,    // Register alamat slave terkunci
    input  wire       rw_reg,      // Register arah transaksi terkunci (0=Write, 1=Read)
    input  wire [7:0] tx_data_reg, // Register data kirim terkunci
    output reg  [7:0] frame_mux    // Byte bingkai 8-bit terpilih untuk dikirim
);

    // Definisi parameter state yang membutuhkan transmisi byte keluar
    localparam [3:0] ST_ADDR  = 4'd2;
    localparam [3:0] ST_WRITE = 4'd4;

    // FC-6: Blok Kombinasional Seleksi Frame Byte
    always @(*) begin
        if (state == ST_ADDR) begin
            frame_mux = {addr_reg[6:0], rw_reg};
        end else if (state == ST_WRITE) begin
            frame_mux = tx_data_reg[7:0];
        end else begin
            frame_mux = 8'h00;
        end
    end

endmodule
