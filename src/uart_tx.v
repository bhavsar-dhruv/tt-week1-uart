`default_nettype none

module uart_tx #(
    parameter [8:0] CLKS_PER_BIT_SLOW = 9'd434,  
    parameter [8:0] CLKS_PER_BIT_FAST = 9'd50   
) 
(
    input  wire       clk,
    input  wire       rst_n,   
    input  wire [7:0] data,    
    input  wire       send,    
    input  wire       fast,   
    output wire       tx,      
    output reg        busy     
);

    
    localparam [8:0] SLOW_LAST = CLKS_PER_BIT_SLOW - 9'd1;
    localparam [8:0] FAST_LAST = CLKS_PER_BIT_FAST - 9'd1;

    reg [9:0] shifter;     
    reg [3:0] bit_idx;     
    reg [8:0] baud_cnt;    
    reg [8:0] baud_last;   
    reg       send_prev;  

    wire send_rise = send & ~send_prev;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shifter   <= 10'h3FF;     // all 1s: TX idles high out of reset
            bit_idx   <= 4'd0;
            baud_cnt  <= 9'd0;
            baud_last <= SLOW_LAST;
            send_prev <= 1'b0;
            busy      <= 1'b0;
        end else begin
            send_prev <= send;        // every cycle, even while busy

            if (!busy) begin
                if (send_rise) begin  // LOAD
                    busy      <= 1'b1;
                    shifter   <= {1'b1, data, 1'b0};
                    bit_idx   <= 4'd0;
                    baud_cnt  <= 9'd0;
                    baud_last <= fast ? FAST_LAST : SLOW_LAST;
                end
            end else begin
                if (baud_cnt == baud_last) begin   // bit boundary
                    baud_cnt <= 9'd0;
                    shifter  <= {1'b1, shifter[9:1]};
                    if (bit_idx == 4'd9) busy <= 1'b0;
                    else                 bit_idx <= bit_idx + 4'd1;
                end else begin
                    baud_cnt <= baud_cnt + 9'd1;
                end
            end
        end
    end

    assign tx = shifter[0];

endmodule

