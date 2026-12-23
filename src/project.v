/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_uart_tx #(
    parameter CLK_FREQ  = 50_000_000, // Tiny Tapeout default project clock is typically 50 MHz
    parameter BAUD_RATE = 115_200     // Fixed baud rate
)(
    input  wire [7:0] ui_in,    // Dedicated inputs: byte to transmit (tx_data)
    output wire [7:0] uo_out,   // Dedicated outputs: [0] = tx_pin, [1] = tx_busy
    input  wire [7:0] uio_in,   // IOs: Input path: [0] = tx_start
    output wire [7:0] uio_out,  // IOs: Output path (unused, tied low)
    output wire [7:0] uio_oe,   // IOs: Enable path (0 = all uio pins configured as inputs)
    input  wire       ena,      // Always 1 when powered (ignored)
    input  wire       clk,      // System clock
    input  wire       rst_n     // Active-low reset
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
    reg                 tx_pin;
    reg                 tx_busy;

    // Input mapping
    wire       tx_start = uio_in[0];
    wire [7:0] tx_data  = ui_in;

    // Output & bidirectional pin mapping
    assign uo_out  = {6'b000000, tx_busy, tx_pin};
    assign uio_out = 8'b00000000;
    assign uio_oe  = 8'b00000000; // Configure all uio pins as inputs

    // Prevent unused signal warnings during Tiny Tapeout synthesis/linting
    wire _unused = &{ena, uio_in[7:1], 1'b0};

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

