# 2×2 Matrix Multiplication Slave with a Shared Booth MAC

A SystemVerilog accelerator for the ETRI 500 nm CMOS process. The slave accepts two matrices of signed 4-bit elements, computes their product on one sequential multiply–accumulate unit, and returns four signed 8-bit elements with the original destination address. The team took the design through logic synthesis. Seung-Hee Cho shared responsibility for RTL design and synthesis.

## How a matrix moves through the core

The external master asserts `valid_in` with two 16-bit matrices and a 4-bit address when `busy` is low. Each input packs the top-left element in the least significant nibble, followed by the top-right, bottom-left and bottom-right elements. The slave latches the request at the rising clock edge. At completion it asserts `valid_out` for one cycle and returns the result in the same row-major order, one byte per element.

The controller computes each two-term dot product with a single radix-2 Booth MAC. One 8-bit adder, inferred from `a + b + cin`, handles both Booth partial-product updates and accumulation. A dedicated register holds C11. After its operands have had their last read, the controller writes C12 into the first row of A, C21 into the first column of B, and C22 into the second row of A.

Results retain the low eight bits of each dot product. For example, two terms of (−8) × (−8) give +128, which the output encodes as `0x80` (−128 as a signed byte).

## Archived synthesis results

These values come from the team’s Oasys-RTL synthesis run for the complete top module `top_matrixmultplier`. The module name preserves the spelling used in the team source.

| Metric | Team run |
|---|---|
| Clock constraint | 20 ns (50 MHz) |
| Reported setup path | 19.118 ns required, 18.897 ns arrival, **+0.221 ns slack** |
| Mapped design | **386 cells**, **247,450 µm²** of cell area |
| Estimated total power | **66.28 mW** |

The synthesis log records VCD activity on 2 of 39 primary inputs and 0 of 79 sequential-element outputs. This limits how well the power estimate represents the workload. The area and timing figures describe the synthesized design before physical layout.

## RTL simulation

The repository includes the original team example and a separate self-checking matrix testbench. Both were run with ModelSim-Altera 10.1d. From the repository root, run these PowerShell commands with ModelSim on your PATH.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
vlib work
vlog -sv -work work -f filelist/slave.f
vsim -c work.tb_top_matrixmultplier -do "run -all; quit -f"
vsim -c work.tb_matrix_check -do "run -all; quit -f"
```

- **Team example, 25 ns clock.** The example multiplies `[[-8, -1], [3, -5]]` by `[[-3, 0], [-7, 1]]` and prints `[[31, -1], [26, -5]]`. It writes the activity waveform to `build/top_matrixmultplier_wave.vcd`.
- **Repository checks, 20 ns clock.** A reference model checks all four result bytes and the returned address on every transaction. The 258 transactions cover the team example, the +128 boundary, and all 256 signed 4-bit operand pairs in the first dot product. The sweep exercises all 16 destination addresses. The run ends with `PASS: 258 matrix products and return addresses matched`.

## Source and synthesis flow

| Path | Contents |
|---|---|
| `top_source/` | Packed data types and master–slave interface |
| `rtl/` | Matrix controller and register file, Booth MAC, shared adder and top module |
| `tb/`, `filelist/slave.f` | Testbenches and ordered simulation source list |
| `sdc/const.sdc` | Team clock and I/O timing constraints |
| `synth/oasys.tcl` | Team synthesis flow adapted to accept external technology files |

The packaged simulation interface declares its time unit and precision before other interface items for compatibility with ModelSim 10.1d. The synthesis input list uses the team's RTL. The packaged simulation file list compiles the register file once.

To run synthesis in a licensed Oasys-RTL environment, generate the team example's VCD first. Set `TECH_LEF`, `CELL_LEF` and `CELL_LIB` to absolute paths for the technology LEF, standard-cell LEF and timing Liberty file, respectively. Launch Oasys from a build directory with the following commands.

```sh
mkdir -p build/oasys
(cd build/oasys && oasys ../../synth/oasys.tcl)
```

The flow reads the RTL, applies the SDC and waveform activity, then writes timing, area and power reports and a mapped netlist under `build/oasys/`. Synthesis figures above are transcribed from the archived team reports. Only RTL simulation was rerun when preparing this repository.
