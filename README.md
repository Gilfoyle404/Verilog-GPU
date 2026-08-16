# Systolic Array

A parameterized N x N **output-stationary systolic array** for matrix
multiplication, written in Verilog, with a self-checking testbench.

```
C = A * B          (A, B, C are N x N matrices)
```

## How it works

The array is a grid of identical processing elements (PEs). Matrix `A`
streams in from the **left**, one row per array row; matrix `B` streams in
from the **top**, one column per array column. Every cycle, each PE:

1. Multiplies its two incoming operands and adds the product into a local
   accumulator.
2. Forwards its operands to its right and bottom neighbours on the next
   cycle (this register-and-forward behaviour is what makes it "systolic" —
   data pulses through the grid like a heartbeat, in step with the clock).

For `PE(i, j)` to see `A[i][k]` and `B[k][j]` on the same cycle for every
`k`, the input streams must be pre-skewed: row `i` of `A` is delayed by `i`
cycles before it reaches the array, and column `j` of `B` is delayed by `j`
cycles. This produces the classic diagonal wavefront of a systolic array.
After enough cycles, `PE(i, j)`'s accumulator holds `C[i][j]`.

```
        B[0][0] B[0][1] B[0][2] B[0][3]      (column skew: 0,1,2,3 cycles)
        B[1][0] B[1][1] B[1][2] B[1][3]
        B[2][0] B[2][1] B[2][2] B[2][3]
        B[3][0] B[3][1] B[3][2] B[3][3]
              |       |       |       |
A[0][*] --> PE(0,0)-PE(0,1)-PE(0,2)-PE(0,3)
A[1][*] --> PE(1,0)-PE(1,1)-PE(1,2)-PE(1,3)
A[2][*] --> PE(2,0)-PE(2,1)-PE(2,2)-PE(2,3)
A[3][*] --> PE(3,0)-PE(3,1)-PE(3,2)-PE(3,3)
(row skew: 0,1,2,3 cycles)
```

## Repository layout

```
rtl/
  pe.v               Single processing element (multiply-accumulate + forward)
  systolic_array.v    Parameterized N x N grid of PEs
tb/
  tb_systolic_array.v Self-checking testbench (fixed + randomized trials)
sim/                  Simulation build output (gitignored contents; created by make)
Makefile              Build/run/clean targets for Icarus Verilog
```

## Module interfaces

### `pe` (`rtl/pe.v`)

| Port    | Dir | Width          | Description                          |
|---------|-----|----------------|---------------------------------------|
| clk     | in  | 1              | Clock                                 |
| rst     | in  | 1              | Synchronous, active-high reset        |
| en      | in  | 1              | Enable: shift inputs & accumulate     |
| a_in    | in  | `DATA_WIDTH`   | Operand from the left neighbour       |
| b_in    | in  | `DATA_WIDTH`   | Operand from the top neighbour        |
| a_out   | out | `DATA_WIDTH`   | `a_in`, registered, to the right neighbour |
| b_out   | out | `DATA_WIDTH`   | `b_in`, registered, to the bottom neighbour |
| acc     | out | `ACC_WIDTH`    | Running accumulator (`acc += a_in*b_in`) |

### `systolic_array` (`rtl/systolic_array.v`)

Parameters: `N` (grid size, default 4), `DATA_WIDTH` (default 8),
`ACC_WIDTH` (default 32).

| Port       | Dir | Width               | Description                                   |
|------------|-----|---------------------|------------------------------------------------|
| clk        | in  | 1                   | Clock                                          |
| rst        | in  | 1                   | Synchronous, active-high reset                 |
| en         | in  | 1                   | Enable                                         |
| a_in_flat  | in  | `N*DATA_WIDTH`      | Row inputs, packed: row `i` in bits `[(i+1)*DATA_WIDTH-1 -: DATA_WIDTH]` |
| b_in_flat  | in  | `N*DATA_WIDTH`      | Column inputs, packed the same way             |
| acc_flat   | out | `N*N*ACC_WIDTH`     | Results, packed: `C[i][j]` in bits `[(i*N+j+1)*ACC_WIDTH-1 -: ACC_WIDTH]` |

Flattened buses are used instead of unpacked array ports so the module
stays portable across simulators and synthesis tools. The caller is
responsible for skewing `a_in_flat`/`b_in_flat` over time — the testbench
(`tb/tb_systolic_array.v`) does this and doubles as a worked example.

## Running the testbench

Requires [Icarus Verilog](http://iverilog.icarus.com/) (`iverilog`/`vvp`).

```sh
# Debian/Ubuntu/WSL:
sudo apt install iverilog gtkwave

make sim     # compile + run; prints PASS/FAIL per trial
make wave    # open the waveform dump (sim/tb_systolic_array.vcd) in GTKWave
make clean   # remove build/sim artifacts
```

Expected output:

```
Trial 0 complete (N=4, 0 mismatches so far).
Trial 1 complete (N=4, 0 mismatches so far).
Trial 2 complete (N=4, 0 mismatches so far).
Trial 3 complete (N=4, 0 mismatches so far).
Trial 4 complete (N=4, 0 mismatches so far).
ALL TESTS PASSED
```

## Testbench

`tb/tb_systolic_array.v` drives a 4x4 array (default parameters) through
five trials:

- **Trial 0** is a fixed, hand-verifiable case: `B` is the identity matrix,
  so the expected result is simply `A` itself.
- **Trials 1-4** use small random signed operands.

For each trial, the testbench builds the properly skewed input streams
from a free-running cycle counter, runs the array for a generous number of
cycles, then compares every `PE(i, j)` accumulator against a golden model
computed with plain integer matrix multiplication. Mismatches are reported
individually; the run finishes with `ALL TESTS PASSED` or a mismatch count.

A VCD waveform is dumped to `sim/tb_systolic_array.vcd` for inspection.

## Design notes / gotchas fixed along the way

- PE resets are **synchronous** (`if (rst)` inside `always @(posedge clk)`),
  not mixed-sensitivity (`posedge rst or posedge clk`), which avoids
  glitch-prone reset behaviour.
- The testbench changes `rst`/`en` with a `#1` delay after each
  `@(posedge clk)`. Without it, those blocking assignments race against the
  DUT's own posedge-triggered always blocks for the *same* clock edge —
  Icarus Verilog's process scheduling order isn't guaranteed, so the very
  first accumulation term can nondeterministically read stale/unknown
  values. This showed up as `X` results specifically on the first cycle's
  border PEs.
- Zero-padding the skewed streams (rather than leaving them undriven) means
  every PE accumulates a well-defined `0` contribution outside its valid
  window, so the testbench can simply run for a fixed, generous number of
  cycles instead of tracking exact per-PE completion times.
