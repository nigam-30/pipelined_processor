# 8-bit Pipelined RISC Processor (Verilog HDL — RTL to GDSII)

An 8-bit, 3-stage pipelined RISC processor designed in **Verilog HDL** and taken through a complete open-source **ASIC RTL-to-GDSII** flow using **Icarus Verilog**, **GTKWave**, **Yosys**, and **OpenLane 2 (`sky130`)**.

The design covers instruction fetch, decode, ALU execution, pipeline registers, register file operations, RAW hazard detection with stalling, pipeline flush on `HALT`, and a latched 8-bit `result` output — verified through behavioral simulation, gate-level synthesis, static timing analysis, place & route, and physical DRC/LVS/Antenna signoff.

## Features

- 8-bit processor datapath, 3-stage pipeline (`IF` → `ID` → `EX`)
- 8-bit ALU (`ADD`, `ADDI`, `SUB`, `SLL`)
- 8 × 8-bit register file (`R0`–`R7`)
- Combinational ROM instruction memory (`instr_mem.v`, ASIC-synthesizable)
- Pipeline registers (`IF/ID`, `ID/EX`)
- Stall-based RAW hazard detection (`stall_raw`)
- Pipeline flush on `HALT` (`flush_halt`) and latched `halt_flag`
- Behavioral simulation & VCD waveforms (**Icarus Verilog** + **GTKWave**)
- RTL synthesis & schematic generation (**Yosys**)
- Complete RTL-to-GDSII physical implementation & signoff (**OpenLane 2** / **OpenROAD** / **Magic** / **Netgen** / **KLayout**)

## Instruction Set

| Instruction | Operation        |
| ----------- | ---------------- |
| `ADD`       | `Rd = Rd + Rs`   |
| `ADDI`      | `Rd = Rd + Imm`  |
| `SUB`       | `Rd = Rd - Rs`   |
| `SLL`       | `Rd = Rd << Imm` |
| `JMP`       | `PC = id_pc + Imm` (unconditional, flushes `IF/ID`) |
| `BEQZ`      | `PC = id_pc + Imm` if `ex_zero == 1` (flushes `IF/ID`) |
| `HALT`      | Stop processor & gate pipeline registers (`halt_en`) |

## Architecture

```
PC
 │
 ▼
Instruction Memory (Combinational ROM)
 │
 ▼
IF/ID Register
 │
 ▼
Control + Register File
 │
 ▼
ID/EX Register
 │
 ▼
ALU
 │
 ▼
Result Output (result[7:0]) & halt_flag
```

## Repository Structure

```
pipelined_processor/
├── README.md
├── LICENSE
├── Pipelined_Processor_Project_Report.pdf
│
├── pipelined_processor_project.srcs/
│   ├── sources_1/imports/src/                  # ASIC-ready Verilog RTL source files
│   │   ├── top.v
│   │   ├── alu.v
│   │   ├── control.v
│   │   ├── pc.v
│   │   ├── reg_file.v
│   │   ├── if_id_reg.v
│   │   ├── id_ex_reg.v
│   │   └── instr_mem.v
│   └── sim_1/imports/sim/                      # Testbenches (RTL + GLS)
│       ├── tb_top.v
│       └── tb_gls.v
│
├── openlane/                                   # OpenLane 2 RTL-to-GDSII flow
│   ├── config.json                             # OpenLane configuration
│   ├── base.sdc                                # Custom SDC timing constraints
│   ├── src/                                    # Staged RTL sources for OpenLane
│   └── runs/PPA_12ns/                          # Signoff-clean run (83.3 MHz, 0 DRC/LVS/Ant)
│       └── final/gds/top.gds
│
├── sim.vvp / gls.vvp / dump.vcd                # Icarus Verilog RTL & GLS binaries + VCD
├── synth_top.v                                 # Yosys synthesized netlist
├── pipelined_processor_waveform.png            # GTKWave simulation waveform
├── pipelined_processor_schematic.yosys_show.svg# Yosys RTL schematic
├── pipelined_processor_place_and_route.png     # OpenROAD Place & Route view
├── pipelined_processor_gds.png                 # KLayout GDSII layout view
└── Outputs/                                    # Earlier Vivado reference outputs
```

## Simulation Waveform (GTKWave)

![Simulation Waveform](pipelined_processor_waveform.png)

Behavioral simulation in Icarus Verilog + GTKWave showing `clk`, `rst`, `result[7:0]`, and `halt_flag`. The processor executes the instruction stream, resolves RAW hazards, and asserts `halt_flag` on reaching `HALT`.

## Yosys Schematic

![Yosys Schematic](pipelined_processor_schematic.yosys_show.svg)

## Place & Route (OpenROAD)

![Place and Route View](pipelined_processor_place_and_route.png)

## Final GDSII Layout (KLayout)

![GDSII Layout](pipelined_processor_gds.png)

## OpenLane Signoff & PPA Frequency Sweep (`sky130`)

A 3-point **Power–Performance–Area (PPA)** sweep was executed across `12.0 ns` (83.3 MHz), `10.0 ns` (100 MHz), and `8.0 ns` (125 MHz) using [base.sdc](openlane/base.sdc) (`0.25 ns` clock uncertainty, `2.0 ns` I/O delay budgets):

| Run Tag | Clock Period (Freq) | Std Cells | Util | Total Power | Setup Slack (`tt_025C_1v80`) | Setup Slack (`ss_100C_1v60`) | Hold Slack | DRC / LVS / Ant |
| ------- | ------------------- | --------- | ---- | ----------- | ----------------------------- | ----------------------------- | ---------- | --------------- |
| `PPA_12ns` | `12.0 ns` (83.3 MHz) | `1607` | `50.5%` | `3.196 mW` | `+5.599 ns` | **`+1.486 ns` (Closed)** | `+0.112 ns` | **0 / 0 / 0** |
| `PPA_10ns` | `10.0 ns` (100 MHz)  | `1613` | `51.0%` | `3.976 mW` | `+3.737 ns` | `-0.247 ns` | `+0.115 ns` | **0 / 0 / 0** |
| `PPA_8ns`  | `8.0 ns` (125 MHz)   | `1636` | `51.9%` | `5.020 mW` | `+2.124 ns` | `-1.159 ns` | `+0.114 ns` | **0 / 0 / 0** |

## Advanced Verification & Formal Signoff

1. **EX-to-ID Data Forwarding & Control Hazards**: Eliminated RAW stalls for both `id_rd` (`rs1`) and `id_rs` (`rs2`), added `JMP` / `BEQZ` branch-flush logic, and added synchronous programmable IMEM (`imem_we`, `imem_waddr`, `imem_wdata`).
2. **Low-Power Halt Clock-Enable Gating**: `halt_en = ~halt_latched` gates `pc`, `if_id_reg`, `id_ex_reg`, `reg_file`, and `result_reg` once `HALT` is reached.
3. **SVA Invariants & 100% Functional Coverage ([tb_top.v](pipelined_processor_project.srcs/sim_1/imports/sim/tb_top.v))**: Self-checking assertions (`R0 == 0`, frozen `PC` on halt, sticky `halt_flag`) and 100% coverage across all opcodes (`ADD`, `ADDI`, `SUB`, `SLL`, `JMP`, `BEQZ`, `HALT`), `fwd_rs1`, `fwd_rs2`, `branch_flush`, and `halt_gate`.
4. **Formal Logic Equivalence Checking (Yosys LEC)**: `equiv_make` / `equiv_struct` / `equiv_simple` / `equiv_induct` proved **319 / 319** `$equiv` points (`0` unproven) between RTL and synthesized netlist.
5. **Post-P&R Sky130 Gate-Level Simulation ([tb_gls.v](pipelined_processor_project.srcs/sim_1/imports/sim/tb_gls.v))**: Verified `PPA_12ns/final/nl/top.nl.v` with Sky130 behavioral cell models (`GLS PASSED (0 errors)`); SDF files for all 9 PVT corners are generated under `openlane/runs/PPA_12ns/final/sdf/`.

## Tools Used

- Verilog HDL
- **Icarus Verilog** (`iverilog` / `vvp`) & **GTKWave**
- **Yosys** (`0.33`)
- **OpenLane 2** (`2.3.10`, `sky130` PDK)
- **OpenROAD** & **KLayout**

## Commands Used

### 1. Simulation & Waveform (Icarus Verilog + GTKWave)
```bash
cd "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor"
iverilog -o sim.vvp pipelined_processor_project.srcs/sources_1/imports/src/*.v pipelined_processor_project.srcs/sim_1/imports/sim/tb_top.v
vvp sim.vvp
gtkwave dump.vcd
```

### 2. Synthesis & Schematic (Yosys)
```bash
cd "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor"
yosys -p "read_verilog pipelined_processor_project.srcs/sources_1/imports/src/*.v; hierarchy -check -top top; proc; opt; fsm; opt; memory; opt; techmap; opt; stat; write_verilog -noattr synth_top.v"
yosys -p "read_verilog pipelined_processor_project.srcs/sources_1/imports/src/*.v; hierarchy -check -top top; proc; opt; show -format svg -prefix top.yosys_show top"
```
To open the schematic interactively in Yosys or view the SVG:
```bash
yosys -p "read_verilog pipelined_processor_project.srcs/sources_1/imports/src/*.v; hierarchy -check -top top; proc; opt; show top"
xdg-open "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor/top.yosys_show.svg"
```

### 3. Formal Equivalence Check (Yosys LEC)
```bash
cd "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor"
yosys -p "
read_verilog pipelined_processor_project.srcs/sources_1/imports/src/*.v
hierarchy -check -top top
proc; flatten; opt; memory_map; opt
rename top gold
design -stash gold_design

read_verilog pipelined_processor_project.srcs/sources_1/imports/src/*.v
hierarchy -check -top top
proc; flatten; opt; memory_map; opt; techmap; opt
rename top gate
design -stash gate_design

design -copy-from gold_design -as gold gold
design -copy-from gate_design -as gate gate
equiv_make gold gate equiv
prep -top equiv
equiv_struct -icells
equiv_simple
equiv_induct
equiv_status -assert
"
```

### 4. RTL-to-GDSII Flow (OpenLane 2.3.10)
OpenLane splits file paths on spaces, so the `openlane/` directory is staged in `/tmp` without spaces, executed there, and copied back:
```bash
rm -rf /tmp/pipelined_openlane
cp -r "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor/openlane" /tmp/pipelined_openlane
/nix/store/9hhfv2x4r4x6v55799pa58jc2yni6awy-python3.11-openlane-2.3.10/bin/openlane --run-tag PPA_12ns -c CLOCK_PERIOD=12.0 /tmp/pipelined_openlane/config.json
cp -r /tmp/pipelined_openlane/runs/PPA_12ns "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor/openlane/runs/"
```

### 5. Inspect Place & Route (OpenROAD) and GDSII (KLayout)
```bash
# Place & Route view in OpenROAD GUI
/nix/store/9hhfv2x4r4x6v55799pa58jc2yni6awy-python3.11-openlane-2.3.10/bin/openlane --run-tag PPA_12ns --flow OpenInOpenROAD /tmp/pipelined_openlane/config.json

# GDSII layout view in KLayout
/nix/store/9hhfv2x4r4x6v55799pa58jc2yni6awy-python3.11-openlane-2.3.10/bin/openlane --run-tag PPA_12ns --flow OpenInKLayout /tmp/pipelined_openlane/config.json
```

### 6. Post-P&R Sky130 Gate-Level Simulation
```bash
cd "/media/nigam/Local Disk/DEMU PROJECT/pipelined processor"
iverilog -DFUNCTIONAL -DUNIT_DELAY="#1" -o gls.vvp \
  /home/nigam/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_fd_sc_hd/verilog/primitives.v \
  /home/nigam/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v \
  openlane/runs/PPA_12ns/final/nl/top.nl.v \
  pipelined_processor_project.srcs/sim_1/imports/sim/tb_gls.v
vvp gls.vvp
```

## Author

**Nigam Mehta**  
[GitHub](https://github.com/nigam-30) · [LinkedIn](https://linkedin.com/in/nigam-mehta-83830528b)

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
