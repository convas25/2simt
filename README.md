# 2SIMT

A small RISC-V SIMT GPU project, starting from an existing five-stage in-order
RV32I CPU. The current RTL is still a **scalar CPU baseline**. This cleanup does
not implement lanes, warps, or Vortex instructions.

## Target

- Parameterized lane and warp counts, targeting **4 lanes per warp and 4 warps**.
- Build on the existing fetch, decode, execute, memory, and writeback stages.
- Add Vortex-inspired `wspawn`, `tmc`, `split`, and `join` incrementally.
- Defer `bar` until basic multithreaded execution works; exclude `tex`.

Instruction encodings and exact extension behavior remain to be specified.

## Layout

```text
rtl/
  cpu.sv             Scalar pipeline integration, stalls, hazards, and redirects
  fetch.sv           Instruction fetch
  decode.sv          RV32I decode and immediates
  execute.sv         Integer operations, forwarding, branches, memory requests
  memory.sv          Data-memory interface and load formatting
  writeback.sv       Writeback data
  regfile.sv         Scalar register file
  pkg/types.sv       RV32I definitions and pipeline records
  files.f            RTL compile order
tb/cpu_tb.sv         Standalone scalar regression and small memory model
scripts/sim.py       Verilator lint/test runner
tests/asm/           Preserved assembly sources and original linker script
```

The scalar reset PC remains `0xaaaaa000`. The instruction and data interfaces
remain 32-bit with byte masks and response signals.

## Run

Use Python 3 and Verilator. Simulation also requires Make and a C++ compiler.
On Windows, run these commands in WSL from this directory:

```sh
python3 scripts/sim.py lint
python3 scripts/sim.py test
```

The regression embeds a short RV32I program, so it needs no RISC-V compiler.
It checks register results and memory effects for forwarding, load-use hazards,
taken and untaken branches, wrong-path stores, JAL/JALR, x0, and byte/halfword
loads and stores. Build products go in ignored `build/`.

The assembly sources in `tests/asm/` are legacy reference programs, not part of
the automated regression. Their original addresses and completion marker are
preserved; the new testbench does not load ELF files or interpret that marker.
They need review before reuse, including separating instruction and scratch
addresses and checking absolute jump targets. The prebuilt CoreMark ELF and its
missing-source workload were removed.

## Incremental SIMT work

Keep the scalar regression passing while introducing each change:

1. Define `NUM_LANES` and `NUM_WARPS` at the future GPU integration point, with
   defaults of 4. Keep architectural RV32I definitions separate from SIMT types
   and custom instruction decoding.
2. Add per-warp PCs and execution state, a scheduler, and warp tags through the
   pipeline. Replace the global scalar hazard assumptions as this is introduced.
3. Extend the register file and execution path for per-lane registers and active
   lane masks. Define memory issue and completion behavior for multiple lanes.
4. Implement and test `wspawn` and `tmc`, then divergence state for `split` and
   `join`. Choose and document encodings before claiming Vortex compatibility.
5. Consider `bar` after multithreaded execution passes its own tests.

These are planned steps, not existing GPU features. Full ISA compliance,
variable-latency memory verification, and SIMT verification remain future work.

## Cleanup

Removed the university-specific SCons tool configuration, Synopsys/VCS/Verdi
wrappers, synthesis/power/lint scripts, scalar Spike/RVFI monitor generation,
and old scalar pipeline illustrations. Resolved merge markers by retaining the
populated CPU and type definitions, and retained the reusable RV32I datapath.
The initial Git commit keeps the original project available in history.
