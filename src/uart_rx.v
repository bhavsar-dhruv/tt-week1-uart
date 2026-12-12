`default_nettype none

module uart_rx #(
    parameter [8:0] CLKS_PER_BIT_SLOW = 9'd434,
    parameter [8:0] CLKS_PER_BIT_FAST = 9'd50
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,           // synchronized serial input
    input  wire       fast,         // synchronized; 1 = 1 Mbaud, 0 = 115200
    output reg  [7:0] rx_data,
    output reg        rx_valid,     // 1-cycle pulse on valid stop bit
    output reg        framing_err   // 1-cycle pulse on bad stop bit
);

    localparam [8:0] SLOW_LAST = CLKS_PER_BIT_SLOW - 9'd1;
    localparam [8:0] FAST_LAST = CLKS_PER_BIT_FAST - 9'd1;
    localparam [8:0] SLOW_HALF = (CLKS_PER_BIT_SLOW >> 1) - 9'd1;
    localparam [8:0] FAST_HALF = (CLKS_PER_BIT_FAST >> 1) - 9'd1;

    localparam [1:0] S_IDLE  = 2'd0;
    localparam [1:0] S_START = 2'd1;
    localparam [1:0] S_DATA  = 2'd2;
    localparam [1:0] S_STOP  = 2'd3;

    reg [1:0] state;
    reg [8:0] baud_cnt;
    reg [8:0] baud_last;
    reg [2:0] bit_idx;
    reg [7:0] shifter;
    reg       rx_prev;

    wire rx_fall = ~rx & rx_prev;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            baud_cnt    <= 9'd0;
            baud_last   <= SLOW_LAST;
            bit_idx     <= 3'd0;
            shifter     <= 8'd0;
            rx_data     <= 8'd0;
            rx_valid    <= 1'b0;
            framing_err <= 1'b0;
            rx_prev     <= 1'b1;
        end else begin
            rx_prev     <= rx;
            rx_valid    <= 1'b0;
            framing_err <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (rx_fall) begin
                        baud_last <= fast ? FAST_LAST : SLOW_LAST;
                        baud_cnt  <= fast ? FAST_HALF : SLOW_HALF;
                        state     <= S_START;
                    end
                end

                S_START: begin
                    if (baud_cnt == 9'd0) begin
                        if (rx == 1'b0) begin
                            baud_cnt <= baud_last;
                            bit_idx  <= 3'd0;
                            state    <= S_DATA;
                        end else begin
                            state <= S_IDLE; // glitch rejection
                        end
                    end else begin
                        baud_cnt <= baud_cnt - 9'd1;
                    end
                end

                S_DATA: begin
                    if (baud_cnt == 9'd0) begin
                        shifter  <= {rx, shifter[7:1]};
                        baud_cnt <= baud_last;
                        if (bit_idx == 3'd7) begin
                            state <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 3'd1;
                        end
                    end else begin
                        baud_cnt <= baud_cnt - 9'd1;
                    end
                end

                S_STOP: begin
                    if (baud_cnt == 9'd0) begin
                        if (rx == 1'b1) begin
                            rx_data  <= shifter;
                            rx_valid <= 1'b1;
                        end else begin
                            framing_err <= 1'b1;
                        end
                        state <= S_IDLE;
                    end else begin
                        baud_cnt <= baud_cnt - 9'd1;
                    end
                end
            endcase
        end
    end

endmodule
