`timescale 1ns / 1ps

module i2c_slave_model #(
    parameter [6:0] SLAVE_ADDR = 7'h50
) (
    input  wire       scl,
    input  wire       sda,
    input  wire       rst,
    input  wire [7:0] read_data,
    input  wire       force_data_nack,
    output reg        slave_sda_oe,
    output reg  [6:0] rx_addr,
    output reg  [7:0] last_write_data,
    output reg        write_valid,
    output reg        rx_master_nack
);

    localparam [2:0] SLV_IDLE      = 3'd0;
    localparam [2:0] SLV_ADDR      = 3'd1;
    localparam [2:0] SLV_ADDR_ACK  = 3'd2;
    localparam [2:0] SLV_RX_DATA   = 3'd3;
    localparam [2:0] SLV_RX_ACK    = 3'd4;
    localparam [2:0] SLV_TX_DATA   = 3'd5;
    localparam [2:0] SLV_TX_ACK    = 3'd6;
    localparam [2:0] SLV_WAIT_STOP = 3'd7;

    reg [2:0] slv_state;
    reg [3:0] bit_cnt;
    reg [7:0] shift_in;
    reg [7:0] tx_shift;
    reg       rw_mode;
    reg       prev_scl;
    reg       prev_sda;

    // Deteksi tepi & reset asinkron (posedge rst)
    always @(posedge rst or negedge sda or posedge sda or posedge scl or negedge scl) begin
        if (rst) begin
            slv_state       = SLV_IDLE;
            bit_cnt         = 4'd0;
            shift_in        = 8'd0;
            tx_shift        = 8'd0;
            rw_mode         = 1'b0;
            prev_scl        = 1'b1;
            prev_sda        = 1'b1;
            slave_sda_oe    = 1'b0;
            rx_addr         = 7'd0;
            last_write_data = 8'd0;
            write_valid     = 1'b0;
            rx_master_nack  = 1'b0;
        end else begin
            // START: tepi turun SDA saat SCL tetap HIGH
            if ((scl === 1'b1) && (prev_scl === 1'b1) && (prev_sda === 1'b1) && (sda === 1'b0)) begin
                slv_state      = SLV_ADDR;
                bit_cnt        = 4'd0;
                shift_in       = 8'd0;
                slave_sda_oe   = 1'b0;
                write_valid    = 1'b0;
                rx_master_nack = 1'b0;
            // STOP: tepi naik SDA saat SCL tetap HIGH
            end else if ((scl === 1'b1) && (prev_scl === 1'b1) && (prev_sda === 1'b0) && (sda === 1'b1)) begin
                slv_state    = SLV_IDLE;
                slave_sda_oe = 1'b0;
            // Tepi naik SCL
            end else if ((prev_scl === 1'b0) && (scl === 1'b1)) begin
                case (slv_state)
                    SLV_ADDR: begin
                        if (bit_cnt < 4'd8) begin
                            shift_in = {shift_in[6:0], sda};
                            bit_cnt  = bit_cnt + 4'd1;
                        end
                    end

                    SLV_RX_DATA: begin
                        if (bit_cnt < 4'd8) begin
                            shift_in = {shift_in[6:0], sda};
                            bit_cnt  = bit_cnt + 4'd1;
                        end
                    end

                    SLV_TX_DATA: begin
                        if (bit_cnt < 4'd8) begin
                            bit_cnt = bit_cnt + 4'd1;
                        end
                    end

                    SLV_TX_ACK: begin
                        rx_master_nack = sda;
                    end

                    default: begin
                    end
                endcase
            // Tepi turun SCL
            end else if ((prev_scl === 1'b1) && (scl === 1'b0)) begin
                case (slv_state)
                    SLV_ADDR: begin
                        if (bit_cnt == 4'd8) begin
                            rx_addr = shift_in[7:1];
                            rw_mode = shift_in[0];
                            if (shift_in[7:1] == SLAVE_ADDR) begin
                                slave_sda_oe = 1'b1; // Kirim ACK alamat
                                slv_state    = SLV_ADDR_ACK;
                            end else begin
                                slave_sda_oe = 1'b0; // NACK alamat
                                slv_state    = SLV_WAIT_STOP;
                            end
                        end
                    end

                    SLV_ADDR_ACK: begin
                        bit_cnt = 4'd0;
                        if (rw_mode == 1'b0) begin
                            slave_sda_oe = 1'b0;
                            shift_in     = 8'd0;
                            slv_state    = SLV_RX_DATA;
                        end else begin
                            tx_shift     = read_data;
                            slave_sda_oe = ~read_data[7];
                            slv_state    = SLV_TX_DATA;
                        end
                    end

                    SLV_RX_DATA: begin
                        if (bit_cnt == 4'd8) begin
                            if (!force_data_nack) begin
                                last_write_data = shift_in;
                                write_valid     = 1'b1;
                                slave_sda_oe    = 1'b1; // ACK data
                            end else begin
                                slave_sda_oe    = 1'b0; // NACK data
                            end
                            slv_state = SLV_RX_ACK;
                        end
                    end

                    SLV_RX_ACK: begin
                        slave_sda_oe = 1'b0;
                        slv_state    = SLV_WAIT_STOP;
                    end

                    SLV_TX_DATA: begin
                        if (bit_cnt < 4'd8) begin
                            tx_shift     = {tx_shift[6:0], 1'b0};
                            slave_sda_oe = ~tx_shift[7];
                        end else begin
                            slave_sda_oe = 1'b0; // Lepas SDA untuk Master NACK
                            slv_state    = SLV_TX_ACK;
                        end
                    end

                    SLV_TX_ACK: begin
                        slv_state = SLV_WAIT_STOP;
                    end

                    default: begin
                        slave_sda_oe = 1'b0;
                    end
                endcase
            end

            prev_scl = scl;
            prev_sda = sda;
        end
    end

endmodule
