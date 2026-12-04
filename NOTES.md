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
| 04 Dec | `HEAD` | 8x4 | 50 MHz | 241 | 0.33% | +14.68 ns | +0.11 ns | 0/0/0 | ~30m | UART TX (RTL + GL 6/6 PASS) |

## Problems hit and fixes
- `docs` & `precheck` failed on first push: `info.yaml` `pinout` was empty and `docs/info.md` still had template placeholders. Fixed and verified with `--check-docs` (`3aa6a66`).
- `viewer` job failed in `gds` workflow: GitHub Pages was not enabled (`Settings -> Pages -> Source: GitHub Actions`). Enabled Pages and re-ran failed jobs.
- Local `--harden` dropped out of WSL during initial Docker pull: pulled `ghcr.io/librelane/librelane:3.1.0.dev4` directly first, then `--harden` downloaded the PDK and completed cleanly.
- Gate-level simulation (`make -B GATES=yes`) initially failed with `No rule to make target .../sg13cmos5l_io.v`: PDK was downloaded but not enabled. Fixed with `ciel enable --pdk-family ihp-sg13cmos5l 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008`.
- Gate-level simulation (`make -B GATES=yes`) then failed with `X` on `uo_out[1:0]` mid-start-bit: synchronous reset caused Yosys/ABC to fold `rst_n` into combinational feedback on `baud_cnt[5]` (`X`-pessimism in 4-state GL sim). Switched to `always @(posedge clk or negedge rst_n)` so `rst_n` maps directly to hardware `RESET_B`; RTL and GL both pass 6/6.
