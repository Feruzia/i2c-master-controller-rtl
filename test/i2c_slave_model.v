`timescale 1ns / 1ps

module i2c_slave_model #(
    parameter [6:0] SLAVE_ADDR = 7'h50
) (
    input  wire       clk_sys,
    input  wire       rst,
    input  wire       scl_bus,
    input  wire       sda_bus,
    input  wire [7:0] tx_byte_in,
    input  wire       force_data_nack,
    output reg        sda_oe,
    output reg  [7:0] rx_byte_out,
    output reg        addr_matched,
    output reg        master_nack_seen,
    output reg  [7:0] start_count,
    output reg  [7:0] stop_count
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
    reg       scl_d;
    reg       sda_d;

    wire scl_rise;
    wire scl_fall;
    wire sda_rise;
    wire sda_fall;
    wire start_det;
    wire stop_det;

    assign scl_rise  =  scl_bus & ~scl_d;
    assign scl_fall  = ~scl_bus &  scl_d;
    assign sda_rise  =  sda_bus & ~sda_d;
    assign sda_fall  = ~sda_bus &  sda_d;
    assign start_det =  scl_bus &  scl_d & sda_fall;
    assign stop_det  =  scl_bus &  scl_d & sda_rise;

    always @(posedge clk_sys) begin
        if (rst) begin
            scl_d            <= 1'b1;
            sda_d            <= 1'b1;
            slv_state        <= SLV_IDLE;
            bit_cnt          <= 4'd0;
            shift_in         <= 8'd0;
            tx_shift         <= 8'd0;
            rw_mode          <= 1'b0;
            sda_oe           <= 1'b0;
            rx_byte_out      <= 8'd0;
            addr_matched     <= 1'b0;
            master_nack_seen <= 1'b0;
            start_count      <= 8'd0;
            stop_count       <= 8'd0;
        end else begin
            scl_d <= scl_bus;
            sda_d <= sda_bus;

            if (start_det) begin
                slv_state        <= SLV_ADDR;
                bit_cnt          <= 4'd0;
                shift_in         <= 8'd0;
                sda_oe           <= 1'b0;
                addr_matched     <= 1'b0;
                master_nack_seen <= 1'b0;
                start_count      <= start_count + 8'd1;
            end else if (stop_det) begin
                slv_state  <= SLV_IDLE;
                sda_oe     <= 1'b0;
                stop_count <= stop_count + 8'd1;
            end else begin
                case (slv_state)
                    SLV_IDLE: begin
                        sda_oe <= 1'b0;
                    end

                    SLV_ADDR: begin
                        sda_oe <= 1'b0;
                        if (scl_rise && (bit_cnt < 4'd8)) begin
                            shift_in <= {shift_in[6:0], sda_bus};
                            bit_cnt  <= bit_cnt + 4'd1;
                        end else if (scl_fall && (bit_cnt == 4'd8)) begin
                            if (shift_in[7:1] == SLAVE_ADDR) begin
                                addr_matched <= 1'b1;
                                rw_mode      <= shift_in[0];
                                sda_oe       <= 1'b1;
                                slv_state    <= SLV_ADDR_ACK;
                            end else begin
                                addr_matched <= 1'b0;
                                sda_oe       <= 1'b0;
                                slv_state    <= SLV_WAIT_STOP;
                            end
                        end
                    end

                    SLV_ADDR_ACK: begin
                        if (scl_fall) begin
                            bit_cnt <= 4'd0;
                            if (rw_mode == 1'b0) begin
                                sda_oe    <= 1'b0;
                                slv_state <= SLV_RX_DATA;
                            end else begin
                                tx_shift  <= tx_byte_in;
                                sda_oe    <= ~tx_byte_in[7];
                                slv_state <= SLV_TX_DATA;
                            end
                        end
                    end

                    SLV_RX_DATA: begin
                        sda_oe <= 1'b0;
                        if (scl_rise && (bit_cnt < 4'd8)) begin
                            shift_in <= {shift_in[6:0], sda_bus};
                            bit_cnt  <= bit_cnt + 4'd1;
                        end else if (scl_fall && (bit_cnt == 4'd8)) begin
                            if (!force_data_nack) begin
                                rx_byte_out <= shift_in;
                            end
                            sda_oe    <= ~force_data_nack;
                            slv_state <= SLV_RX_ACK;
                        end
                    end

                    SLV_RX_ACK: begin
                        if (scl_fall) begin
                            sda_oe    <= 1'b0;
                            slv_state <= SLV_WAIT_STOP;
                        end
                    end

                    SLV_TX_DATA: begin
                        if (scl_rise && (bit_cnt < 4'd8)) begin
                            bit_cnt <= bit_cnt + 4'd1;
                        end else if (scl_fall) begin
                            if (bit_cnt < 4'd8) begin
                                tx_shift <= {tx_shift[6:0], 1'b0};
                                sda_oe   <= ~tx_shift[6];
                            end else begin
                                sda_oe    <= 1'b0;
                                slv_state <= SLV_TX_ACK;
                            end
                        end
                    end

                    SLV_TX_ACK: begin
                        sda_oe <= 1'b0;
                        if (scl_rise) begin
                            master_nack_seen <= sda_bus;
                        end else if (scl_fall) begin
                            slv_state <= SLV_WAIT_STOP;
                        end
                    end

                    SLV_WAIT_STOP: begin
                        sda_oe <= 1'b0;
                    end

                    default: begin
                        slv_state <= SLV_IDLE;
                        sda_oe    <= 1'b0;
                    end
                endcase
            end
        end
    end

endmodule