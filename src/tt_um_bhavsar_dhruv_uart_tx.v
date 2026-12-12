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

    // 2-flop synchronizers for asynchronous control/serial inputs
    reg [1:0] send_sync;
    reg [1:0] baud_sync;
    reg [1:0] rx_sync;
    reg [1:0] loop_sync;
    reg       send_prev;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            send_sync <= 2'b00;
            baud_sync <= 2'b00;
            rx_sync   <= 2'b11; // UART RX idles high
            loop_sync <= 2'b00;
            send_prev <= 1'b0;
        end else begin
            send_sync <= {send_sync[0], uio_in[0]};
            baud_sync <= {baud_sync[0], uio_in[1]};
            rx_sync   <= {rx_sync[0],   uio_in[2]};
            loop_sync <= {loop_sync[0], uio_in[3]};
            send_prev <= send_sync[1];
        end
    end

    wire send_rise = send_sync[1] & ~send_prev;

    // UART RX: decodes incoming serial stream on uio_in[2]
    wire [7:0] rx_data;
    wire       rx_valid;
    wire       rx_framing_err;

    uart_rx u_rx (
        .clk         (clk),
        .rst_n       (rst_n),
        .rx          (rx_sync[1]),
        .fast        (baud_sync[1]),
        .rx_data     (rx_data),
        .rx_valid    (rx_valid),
        .framing_err (rx_framing_err)
    );

    // 16-byte standard flop memory (FIFO) buffering host/RX bytes -> TX
    wire       mem_push = loop_sync[1] ? rx_valid : send_rise;
    wire [7:0] mem_din  = loop_sync[1] ? rx_data  : ui_in;
    wire [7:0] mem_dout;
    wire       mem_empty;
    wire       mem_full;

    reg        tx_kick;
    wire       tx_busy;
    wire       tx;
    wire       mem_pop = tx_kick;

    fifo #(
        .W          (8),
        .DEPTH_LOG2 (4)
    ) u_mem (
        .clk   (clk),
        .rst_n (rst_n),
        .push  (mem_push),
        .din   (mem_din),
        .pop   (mem_pop),
        .dout  (mem_dout),
        .empty (mem_empty),
        .full  (mem_full)
    );

    // Trigger uart_tx whenever memory has data and TX is idle
    reg framing_err_latched;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_kick             <= 1'b0;
            framing_err_latched <= 1'b0;
        end else begin
            tx_kick <= (!mem_empty && !tx_busy && !tx_kick);
            if (rx_framing_err) begin
                framing_err_latched <= 1'b1;
            end
        end
    end

    uart_tx instanc_1 (
        .clk   (clk),
        .rst_n (rst_n),
        .data  (mem_dout),
        .send  (tx_kick),
        .fast  (baud_sync[1]),
        .tx    (tx),
        .busy  (tx_busy)
    );

    assign uo_out  = {3'b000, framing_err_latched, mem_full, ~mem_empty, tx_busy, tx};
    assign uio_out = 8'b0;
    assign uio_oe  = 8'b0;

    wire _unused = &{ena, uio_in[7:4], 1'b0};

endmodule
