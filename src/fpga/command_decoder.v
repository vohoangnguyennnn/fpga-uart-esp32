module command_decoder(
    input wire clk,
    input wire rst_n,
    input wire rx_valid,
    input wire [7:0] rx_data,

    output reg [3:0] led
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            led <= 4'b0000;
        else if (rx_valid) begin
            case (rx_data[7:4])
                4'h1: led <= rx_data[3:0]; // command LED
                default: led <= led;
            endcase
        end
    end

endmodule