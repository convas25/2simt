# 2SIMT Architecture

**Project status — Planning phase**

2SIMT is a proposed four-lane RISC-V SIMT core. Four resident warps would share a single pipeline capable of issuing one warp instruction per cycle.

## Planned configuration

| Parameter | Value |
| --- | --- |
| RTL | SystemVerilog |
| ISA | RV32I subset with custom SIMT instructions |
| Resident warps | 4 |
| Threads per warp | 4 |
| Pipeline | 5 stages, single issue, in order per warp |
| Warp scheduling | Round-robin |
| Register file | 32 × 32-bit registers per thread |
| Data memory | 8 KiB scratchpad, 4 banks |

## Block diagram

```mermaid
flowchart TB
    subgraph control["Warp control"]
        W["4 warp contexts<br/>PC · mask · reconvergence stack"] --> S["Round-robin scheduler"]
        H["Register scoreboard"] --> S
    end

    S --> F["IF · Fetch"]
    I["Instruction memory"] --> F
    F --> D["ID · Decode and register read"]
    R["Register file<br/>4 lane banks"] --> D

    subgraph lanes["EX · Integer execution"]
        direction LR
        L0["Lane 0"] ~~~ L1["Lane 1"] ~~~ L2["Lane 2"] ~~~ L3["Lane 3"]
    end

    D --> lanes
    lanes -. Branch and mask updates .-> W
    lanes --> M["MEM · Memory access / ALU bypass"]
    M -->|Load / store| L["Load/store unit<br/>Request tracking"]
    L <--> A["8 KiB scratchpad<br/>4 banks"]
    M -->|ALU result| B["WB · Masked writeback"]
    L -->|Load result| B
    B --> R
    B -. Clear destination .-> H
    D -. Reserve destination .-> H

    classDef stage fill:#163451,stroke:#527fa5,color:#fff
    classDef lane fill:#115e59,stroke:#2c948b,color:#fff
    classDef state fill:#edf2f7,stroke:#8a9fb5,color:#172d43
    class F,D,M,B stage
    class L0,L1,L2,L3 lane
    class W,S,H,I,R,L,A state
    style control fill:transparent,stroke:#8598ac
    style lanes fill:transparent,stroke:#2c948b
```

## Warp scheduling

Each warp has its own program counter, active mask and reconvergence stack. The scheduler skips stalled warps and rotates among ready warps. A warp can issue its next instruction once its previous instruction clears EX and its operands are ready.

The scoreboard tracks pending writes by warp ID and register number. A pending destination blocks reads and writes to that register. Independent arithmetic can proceed while a load is outstanding.

## SIMT instructions

| Instruction | Operation |
| --- | --- |
| `wspawn` | Start additional warps at a specified PC |
| `tmc` | Set the active mask or terminate the warp with a zero mask |
| `split` | Mark a branch as potentially divergent and specify its join PC |
| `join` | Switch to the deferred path or restore the original mask |

### Branch divergence

When active lanes disagree on a branch, the warp executes the taken path first. The stack stores the fall-through PC, deferred mask, original mask and join PC.

For example, if lanes 0 and 2 take the branch, the warp runs the taken path with mask `0101`. At the first `join`, it switches to the fall-through path with mask `1010`. At the second `join`, it pops the stack and restores `1111`.

## Memory and writeback

Consecutive 32-bit words map to consecutive scratchpad banks. The load/store unit services requests to different banks in parallel and serializes requests to the same bank.

Each warp supports one outstanding memory instruction. The load/store unit tracks the warp ID, destination register, original lane mask and remaining requests. Writeback uses the mask captured at issue so a later branch cannot change which lanes receive the result.
