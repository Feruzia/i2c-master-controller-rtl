`timescale 1ns / 1ps

module tx_frame_mux (
    input  wire       frame_sel,   // 0 = {addr_reg, rw_reg}, 1 = tx_data_reg
    input  wire [6:0] addr_reg,    // Register alamat slave terkunci
    input  wire       rw_reg,      // Register arah transaksi terkunci (0=Write, 1=Read)
    input  wire [7:0] tx_data_reg, // Register data kirim terkunci
    output wire [7:0] frame_mux    // Byte bingkai 8-bit terpilih untuk dikirim
);

    assign frame_mux = frame_sel ? tx_data_reg : {addr_reg, rw_reg};

endmodule
