<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This project (`tt_um_bhavsar_dhruv_uart_tx`) is an 8N1 UART transmitter running at 50 MHz. Asynchronous control inputs `SEND` (`uio_in[0]`) and `BAUD_FAST` (`uio_in[1]`) pass through 2-flop synchronizers. On a rising edge of `SEND` while `BUSY` (`uo_out[1]`) is low, it latches `DATA` (`ui_in[7:0]`) into a 10-bit shift register (`{1'b1, data, 1'b0}`) and shifts out LSB-first on `TX` (`uo_out[0]`) at either 115200 baud (`BAUD_FAST=0`, 434 clocks/bit) or 1 Mbaud (`BAUD_FAST=1`, 50 clocks/bit).

## How to test

Hold the byte to transmit on `ui_in[7:0]`, select the baud rate on `uio_in[1]` (`0` = 115200 baud, `1` = 1 Mbaud), and raise `uio_in[0]` (`SEND`) until `uo_out[1]` (`BUSY`) goes high, then lower `SEND`. Decode the 8N1 serial frame on `uo_out[0]` (`TX`).

## External hardware

None required (optionally connect a 3.3 V USB-UART adapter to `uo_out[0]`).
