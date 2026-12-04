`default_nettype none

module tt_um_bhavsar_dhruv_uart_tx (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,      // always 1 when powered, so you can ignore it
    input  wire       clk,      // clock (50 MHz)
    input  wire       rst_n     // active-low reset
);

    wire tx, busy;
    reg [1:0] send_sync, baud_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            send_sync <= 2'b00;
            baud_sync <= 2'b00;
        end else begin
            send_sync <= {send_sync[0], uio_in[0]};
            baud_sync <= {baud_sync[0], uio_in[1]};
        end
    end

    uart_tx instanc_1 (
        .clk   (clk),
        .rst_n (rst_n),
        .data  (ui_in),
        .send  (send_sync[1]),
        .fast  (baud_sync[1]),
        .tx    (tx),
        .busy  (busy)
    );

    assign uo_out  = {6'b000000, busy, tx};
    assign uio_out = 8'b0;
    assign uio_oe  = 8'b0;

    wire _unused = &{ena, uio_in[7:2], 1'b0};

endmodule
