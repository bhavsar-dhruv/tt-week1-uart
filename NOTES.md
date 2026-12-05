# Week 1 notes: UART TX through the Tiny Tapeout IHP flow

## Environment
- Laptop: ASUS-Vivobook16, WSL Ubuntu, `ttenv` (LibreLane `3.1.0.dev4`, PDK `ihp-sg13cmos5l`, `cocotb 2.0.1`, `Icarus Verilog 13.0`, `Python 3.12`)
- Repo: `git@github.com:bhavsar-dhruv/tt-week1-uart.git`

## Rebuild from scratch
```bash
ttenv
git clone git@github.com:bhavsar-dhruv/tt-week1-uart.git && cd tt-week1-uart
git clone https://github.com/TinyTapeout/tt-support-tools tt
verilator --lint-only -Wall -Isrc src/*.v
cd test && make -B && python -m cocotb_tools.check_results results.xml && cd ..
./tt/tt_tool.py --pdk $PDK --create-user-config && ./tt/tt_tool.py --pdk $PDK --harden
# gate level: see S14
```

## Command log (what each command did)
| Date | Command | What it did / what I learned |
|---|---|---|
| 28 Nov | `git clone https://github.com/TinyTapeout/ttihp-verilog-template tt-week1-uart` + `tt/` setup | Created separate Week 1 practice repo in `~/asic/tt-week1-uart`, added `tt/` to `.gitignore`, pushed to GitHub. |
| 28 Nov | `./tt/tt_tool.py --pdk ihp-sg13cmos5l --check-docs` | Caught empty `pinout` in `info.yaml` and template placeholders in `docs/info.md`; fixed and pushed (`3aa6a66`). |
| 28 Nov | `docker pull ghcr.io/librelane/librelane:3.1.0.dev4` | Cached the LibreLane Docker image locally before running `--harden`. |
| 28 Nov | `./tt/tt_tool.py --pdk ihp-sg13cmos5l --create-user-config && ./tt/tt_tool.py --pdk ihp-sg13cmos5l --harden` | Downloaded `ihp-sg13cmos5l` PDK (`89d42ee...`) and ran all 80 LibreLane stages for `tt_um_example` (`1x1`). |
| 28 Nov | `./tt/tt_tool.py --pdk ihp-sg13cmos5l --print-stats` | Printed global placement utilisation (`2.787%`) and wire length (`1629 um`). |
| 04 Dec | `verilator --lint-only -Wall -Isrc src/*.v` | Caught 2 real bugs in `tt_um_bhavsar_dhruv_uart_tx.v` (1-flop sync chain / unused `baud_sync`, reversed `uo_out` bit order) plus `UNUSEDSIGNAL` and `EOFNEWLINE`; fixed until 0 warnings. |
| 04 Dec | `cd test && make -B && python -m cocotb_tools.check_results results.xml` | Ran 6-test UART cocotb suite (`test_idle_after_reset`, `test_bytes_1mbaud`, `test_bytes_115200`, `test_random_bytes`, `test_frame_length`, `test_send_held_high_sends_once`): `TESTS=6 PASS=6 FAIL=0 SKIP=0`. |
| 04 Dec | `./tt/tt_tool.py --pdk ihp-sg13cmos5l --create-user-config && ./tt/tt_tool.py --pdk ihp-sg13cmos5l --harden` | Updated `user_config.json` for `8x4` (`1724.16 x 710.64 um`) and hardened UART TX (`241` stdcells, `0.33%` util, `0/0/0` DRC/LVS/ant). |
| 04 Dec | `ciel enable --pdk-family ihp-sg13cmos5l 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008` | Enabled the downloaded IHP PDK symlink so `make -B GATES=yes` could find `sg13cmos5l_io.v` and `sg13cmos5l_stdcell.v`. |
| 04 Dec | `fst2vcd test/tb.fst -o /tmp/tb.vcd` | Converted gate-level waveform to VCD to trace the first `X` back to `baud_cnt[5]` (`_321_`) at `t = 0`. |
| 04 Dec | `cd test && make -B GATES=yes && python -m cocotb_tools.check_results results.xml` | After switching RTL to async `negedge rst_n` and re-hardening, all 6 gate-level tests passed (`TESTS=6 PASS=6 FAIL=0 SKIP=0`). |
| 04 Dec | `./tt/tt_tool.py --pdk ihp-sg13cmos5l --check-docs && git push` | Updated `docs/info.md` for UART TX, verified docs check, and pushed `fb2d161` to GitHub Actions. |

## Flow stage -> file -> what it told us
| Stage | File | Note |
|---|---|---|
| 1. Lint | `runs/wokwi/01-verilator-lint/verilator-lint.log` | Verilator 5.046 ran in 0.042 s with 0 lint errors and 0 warnings. |
| 2. Synthesis | `runs/wokwi/06-yosys-synthesis/reports/stat.rpt` | Yosys 0.69 mapped `tt_um_example` to IHP `sg13cmos5l` standard cells (87 cells total post-PnR). |
| 3. Floorplan | `runs/wokwi/13-openroad-floorplan/` | Applied Tiny Tapeout's `1x1` template DEF (die area, standard-cell rows, pins, power grid). |
| 4. Placement | `runs/wokwi/28-openroad-globalplacement/openroad-globalplacement.log`, `runs/wokwi/34-openroad-detailedplacement/` | Global placement reported `2.787%` utilisation and `1629 um` wire length; detailed placement snapped cells to rows. |
| 5. CTS | `runs/wokwi/35-openroad-cts/` | Reported `Net "clk" has 0 sinks` (expected here only because `tt_um_example` is a pure combinational adder with no flip-flops). |
| 6. Routing | `runs/wokwi/39-openroad-globalrouting/`, `runs/wokwi/44-openroad-detailedrouting/` | Planned and routed wires on Metal1–Metal4; `route__drc_errors` converged from 4 (iter 0) to 0. |
| 7. Signoff | `runs/wokwi/55-openroad-stapostpnr/nom_typ_1p20V_25C/max.rpt`, `min.rpt`, `runs/wokwi/62-magic-drc/`, `runs/wokwi/66-netgen-lvs/`, `runs/wokwi/46-openroad-checkantennas-1/` | STA worst setup slack `+10.30 ns`, worst hold slack `+7.86 ns`; Magic DRC `0`, Netgen LVS `0`, Antenna `0`. |
| 8. GDS | `runs/wokwi/final/gds/tt_um_example.gds`, `runs/wokwi/final/nl/tt_um_example.nl.v`, `runs/wokwi/final/metrics.json` | Wrote final GDSII layout, unpowered gate-level netlist, and `metrics.json` (`design__instance__utilization = 2.84%`). |

## Flow runs log
| Date | Commit | Tiles | Clock | Cells | Util. | Worst setup | Worst hold | DRC/LVS/ant. | Runtime | Result |
|---|---|---|---|---|---|---|---|---|---|---|
| 28 Nov | `3aa6a66` | 1x1 | 50 MHz | 87 | 2.84% | +10.30 ns | +7.86 ns | 0/0/0 | 1m08s | template |
| 04 Dec | `fb2d161` | 8x4 | 50 MHz | 241 | 0.33% | +14.68 ns | +0.11 ns | 0/0/0 | ~30m | UART TX (RTL + GL 6/6 PASS) |

## Gate-level (`GATES=yes`) debugging approach & resolution
1. **Symptom:** RTL simulation (`make -B`) passed `6/6`, and in gate-level simulation (`make -B GATES=yes`), `test_idle_after_reset` passed (`uo_out = 00000001`), but all 5 active-transmission tests failed with `ValueError: Can't convert LogicArray to int: it contains non-0/1 values` (`uo_out = 000000XX`) mid-start-bit (`700 ns` at 1 Mbaud).
2. **Ruled out testbench timing races:**
   - Moved cocotb input drives (`rst_n`, `ui_in`, `uio_in`) to `FallingEdge(dut.clk)` so inputs never change at the exact `posedge clk` timestamp.
   - Tested compiling with `-gno-specify` to rule out `$setuphold` notifier `X`s in `sg13cmos5l_dfrbpq_1`.
   - The `X` still appeared at the exact same cycle (`700 ns`, 18 cycles after `BUSY` rose).
3. **Traced the `X` in `tb.fst`:**
   - Converted `test/tb.fst` to VCD (`fst2vcd`) and inspected the first `X` transitions.
   - Traced backward: `uo_out[1:0]` (`shifter[0]` / `busy`) -> `_218_` (`nor4_2`) -> `_216_` (`nand2b_1`) -> `net105` -> `_321_` (`\instanc_1.baud_cnt[5]`, cell `sg13cmos5l_dfrbpq_1`).
   - Checked `_321_.Q` from `t = 0`: **`baud_cnt[5]` started at `X` at `t = 0` and never cleared during `rst_n = 0`**.
4. **Root cause (`X`-pessimism with synchronous reset):**
   - Because the RTL originally used synchronous reset (`always @(posedge clk) if (!rst_n)`), Yosys/ABC tied every flop's hardware `RESET_B` pin to `tiehi` (`1`) and folded `rst_n` into combinational `D` logic (`a21oi_1` `_180_`).
   - On `baud_cnt[5]`, its own `Q` fed back into its `D` logic in a way that `rst_n = 0` could not mask `X` in 4-state gate-level simulation, so `baud_cnt[5]` stayed `X` through reset and leaked out once `baud_cnt` started counting.
5. **Fix & verification:**
   - Switched both `src/tt_um_bhavsar_dhruv_uart_tx.v` and `src/uart_tx.v` to asynchronous active-low reset (`always @(posedge clk or negedge rst_n)`), mapping `rst_n` directly to the hardware `RESET_B` pin on `sg13cmos5l_dfrbpq_1`.
   - Re-ran Verilator lint, RTL cocotb (`6/6`), `8x4` `--harden` (`241` cells, `0/0/0` DRC/LVS/ant), and `make -B GATES=yes` (`6/6 PASS`).

## Problems hit and fixes
- `docs` & `precheck` failed on first push: `info.yaml` `pinout` was empty and `docs/info.md` still had template placeholders. Fixed and verified with `--check-docs` (`3aa6a66`).
- `viewer` job failed in `gds` workflow: GitHub Pages was not enabled (`Settings -> Pages -> Source: GitHub Actions`). Enabled Pages and re-ran failed jobs.
- Local `--harden` dropped out of WSL during initial Docker pull: pulled `ghcr.io/librelane/librelane:3.1.0.dev4` directly first, then `--harden` downloaded the PDK and completed cleanly.
- Gate-level simulation (`make -B GATES=yes`) initially failed with `No rule to make target .../sg13cmos5l_io.v`: PDK was downloaded but not enabled. Fixed with `ciel enable --pdk-family ihp-sg13cmos5l 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008`.
- Gate-level simulation (`make -B GATES=yes`) then failed with `X` on `uo_out[1:0]` mid-start-bit: synchronous reset caused Yosys/ABC to fold `rst_n` into combinational feedback on `baud_cnt[5]` (`X`-pessimism in 4-state GL sim). Switched to `always @(posedge clk or negedge rst_n)` so `rst_n` maps directly to hardware `RESET_B`; RTL and GL both pass 6/6.
