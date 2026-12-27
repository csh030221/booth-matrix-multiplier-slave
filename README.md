# 2×2 Matrix Multiplication Slave with a Shared Booth MAC

Our team designed a SystemVerilog accelerator for ETRI 500 nm CMOS with a **250,000 µm²** cell-area budget and a **62.5 MHz** synthesis target. One sequential Booth multiply–accumulate unit computes all eight signed 4-bit products for a 2×2 matrix multiplication. Oasys-RTL mapped the design to **246,989 µm²** with **+390.6 ps** of setup slack.

Seung-Hee Cho shared responsibility for RTL design and logic synthesis.

## Datapath and interface

The master supplies two 16-bit matrices and a 4-bit destination address, asserting `valid_in` while `busy` is low. Each matrix packs its elements in row-major order, starting with the top-left element in the least significant nibble. The slave captures the request on a rising edge. When `valid_out` pulses, the 32-bit result contains four signed 8-bit elements in the same order, and `output_addr` carries the original address.

- **Shared adder.** The radix-2 Booth steps and the dot-product accumulator use one 8-bit adder. The implementation in [kogge_stone.sv](rtl/kogge_stone.sv) precomputes sums and carries for both carry-in values, then uses a hierarchy of multiplexers to select the result. The project report calls the adder Kogge–Stone. The published RTL implements conditional-sum selection.
- **Signed saturation.** Two products of (−8) × (−8) sum to +128, the only possible dot product above the signed 8-bit range. The MAC clamps it to +127.

### How four results fit in one extra register

The [matrix scheduler](rtl/regfile.sv) produces C11, C12, C21 and C22 in that order. Each element needs two products. The [MAC](rtl/slave_core.sv) uses four radix-2 Booth steps per product and the same adder for accumulation. Including the scheduler handshakes, each result takes **13 clock periods**. The table counts rising edges from the edge that asserts the external `busy` signal.

| Elapsed clocks | Result captured | Storage in `regfile.sv` | Why the write is safe |
| ---: | --- | --- | --- |
| 13 | C11 | `c11_reg` | C12 still needs row 1 of A and C21 still needs column 1 of B. |
| 26 | C12 | `top_a_reg[7:0]` | Both results that use row 1 of A are complete. |
| 39 | C21 | `{top_b_reg[11:8], top_b_reg[3:0]}` | C22 uses only column 2 of B. |
| 52 | C22 | `top_a_reg[15:8]` | The last operands have been consumed. The full result is now valid. |

The operand registers supply **24 of the 32 result bits**. Only C11 needs a dedicated 8-bit result register. The original destination address remains in `addr_reg` throughout the transaction.

## Logic synthesis

| Metric | Archived Oasys-RTL result |
|---|---|
| Clock constraint | 16 ns (62.5 MHz) |
| Reported setup path | 15.118 ns required, 14.7274 ns arrival, **+390.6 ps slack** |
| Mapped cells | **421**, including 76 flip-flops |
| Mapped cell area | **246,989 µm²** |
| Estimated total power | **95.09 mW** |

The project report records an early synthesis result above 300,000 µm². The final RTL combines register reuse with selective reset. The scheduler resets its control state, loads the operand registers on request acceptance and only asserts `valid_out` after the final write. This lets the datapath use registers without reset. The final mapped cell area is **3,011 µm² below the budget**. The report gives no separate area figure for each change.

The figures come from the team's timing, area, design metrics and power reports. Cell area is the sum of the mapped cells. Power is a synthesis estimate for the recorded workload. The project reached logic synthesis.

## Verification

The team's SystemVerilog testbench checks the full result matrix and destination address against an independent signed arithmetic model. Its default run covers 12 directed cases, all 256 signed 4-bit scalar operand pairs embedded in matrices, and 1,000 random matrix transactions. The directed cases include saturation when every input element is −8.

All **1,268 transactions** matched at a 16 ns clock in ModelSim-Altera 10.1d, covering all 16 destination addresses. A separate repository regression also passed 258 transactions, including requests whose inputs change after acceptance.

An independent check of the team's RTL and synthesized-netlist waveforms found matching matrices and addresses for all 1,268 transactions in each trace. Across all 1,268 transactions in the RTL rerun, `valid_out` rose **52 periods (832 ns)** after `busy` rose. This is the latency of one accepted request.

### Run the RTL tests

From the repository root in PowerShell, with ModelSim or Questa on your PATH, create the library once and run the two testbenches.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
vlib work
vlog -sv -work work -f filelist/slave.f
vsim -c -t 1ps work.tb_top_matrixmultplier -do "run -all; quit -f"
vsim -c -t 1ps work.tb_matrix_check -do "run -all; quit -f"
```

The team testbench prints `MATRIX_TB_PASS: all 1268 matrix transactions matched` and writes `build/top_matrixmultplier_wave.vcd`. The separate regression prints `PASS: 258 matrix products and return addresses matched`.

To check the schedule, open the VCD and follow `dut.REG.idx`, `dut.CORE.state_reg` and the top-level `busy` and `valid_out` signals. ModelSim 10.1d reports a zero-width replication warning at the sign extension in [slave_core.sv](rtl/slave_core.sv). Both RTL tests completed with the 4-bit input configuration.

## Source and synthesis flow

| Path | Contents |
|---|---|
| [top_source/](top_source/) | Packed operand and result types, external master–slave interface |
| [rtl/](rtl/) | Matrix scheduler and register file, Booth MAC, conditional-sum adder and top module |
| [tb/](tb/) | Shared driver and scoreboard, RTL and netlist testbenches, additional RTL regression |
| [filelist/slave.f](filelist/slave.f) | RTL simulation compilation order |
| [sdc/const.sdc](sdc/const.sdc) | 16 ns clock and I/O timing constraints |
| [synth/oasys.tcl](synth/oasys.tcl) | Team synthesis flow with external technology-file paths |

The top module retains its source spelling, `top_matrixmultplier`. The public simulation interface places its time declarations first for compatibility with ModelSim 10.1d.

To run synthesis in a licensed Oasys-RTL environment, generate the team testbench VCD first. Set `TECH_LEF`, `CELL_LEF` and `CELL_LIB` to the absolute paths to your technology LEF, standard-cell LEF and timing Liberty file. Launch Oasys with the following commands from the repository root.

```sh
mkdir -p build/oasys
(cd build/oasys && oasys ../../synth/oasys.tcl)
```

The flow writes reports and the mapped Verilog netlist to `build/oasys/`. For netlist simulation, use a separate simulation library. Compile the top package and interface, your standard-cell Verilog models, the generated `top_syn.v`, the shared `tb/tb_pkg.sv` and `tb/tb_top_matrixmultplier_syn.sv`, then run `tb_top_matrixmultplier_syn`. Synthesis and netlist simulation use the team's archived results here. RTL simulation was rerun from the packaged sources.
