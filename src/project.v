/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_uart_tx #(
    parameter CLK_FREQ  = 50_000_000, // System clock frequency in Hz
    parameter BAUD_RATE = 115_200     // Fixed baud rate
)(
    input  wire       clk,            // System clock
    input  wire       rst_n,          // Active-low synchronous reset
    input  wire       tx_start,       // Pulse high for 1 cycle to start transmission
    input  wire [7:0] tx_data,        // Byte to transmit
    output reg        tx_pin,         // Serial output pin
    output reg        tx_busy         // High while transmitting
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer COUNTER_W    = $clog2(CLKS_PER_BIT);

    // State encoding
    localparam [1:0] S_IDLE  = 2'b00,
                     S_START = 2'b01,
                     S_DATA  = 2'b10,
                     S_STOP  = 2'b11;

    reg [1:0]           state;
    reg [COUNTER_W-1:0] clk_cnt;
    reg [2:0]           bit_idx;
    reg [7:0]           data_buf;

    always @(posedge clk) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            clk_cnt  <= 0;
            bit_idx  <= 0;
            data_buf <= 8'd0;
            tx_pin   <= 1'b1; // UART idle state is logic HIGH
            tx_busy  <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    tx_pin  <= 1'b1;
                    clk_cnt <= 0;
                    bit_idx <= 0;
                    if (tx_start) begin
                        data_buf <= tx_data;
                        tx_busy  <= 1'b1;
                        state    <= S_START;
                    end else begin
                        tx_busy  <= 1'b0;
                    end
                end

                S_START: begin
                    tx_pin <= 1'b0; // Start bit is logic LOW
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= 0;
                        state   <= S_DATA;
                    end
                end

                S_DATA: begin
                    tx_pin <= data_buf[bit_idx]; // Send LSB first
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= 0;
                        if (bit_idx < 3'd7) begin
                            bit_idx <= bit_idx + 1'b1;
                        end else begin
                            bit_idx <= 0;
                            state   <= S_STOP;
                        end
                    end
                end

                S_STOP: begin
                    tx_pin <= 1'b1; // Stop bit is logic HIGH
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= 0;
                        tx_busy <= 1'b0;
                        state   <= S_IDLE;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
