`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/24/2026 04:51:50 PM
// Design Name: 
// Module Name: uart_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module uart_top(
    input wire clk,
    input wire rst_n,
    input wire uart_rx,

    output wire led0,
    output wire led1,
    output wire led2,
    output wire led3
);

    wire [7:0] rx_data;
    wire rx_valid;
    wire [3:0] led;

    // UART RX
    uart_rx u_rx(
        .clk(clk),
        .rst_n(rst_n),
        .uart_rx(uart_rx),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    // Command decoder
    command_decoder u_cmd(
        .clk(clk),
        .rst_n(rst_n),
        .rx_valid(rx_valid),
        .rx_data(rx_data),
        .led(led)
    );

    assign {led3, led2, led1, led0} = led;

endmodule
