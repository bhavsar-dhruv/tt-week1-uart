<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This is the baseline Tiny Tapeout template project (`tt_um_example`) used in Week 1 to verify the RTL-to-GDS flow before adding the 8N1 UART transmitter. It computes the 8-bit combinational sum `uo_out = ui_in + uio_in`.

## How to test

Drive two 8-bit values on `ui_in` and `uio_in` (with `uio_oe = 0` so all bidirectional pins act as inputs) and verify `uo_out` equals `(ui_in + uio_in) & 0xFF`.

## External hardware

None.
