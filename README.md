# SignalForge FPGA
**Streaming fixed-point DSP accelerator | SystemVerilog RTL & functional verification**

SignalForge implements a configurable, eight-tap symmetric finite impulse response (FIR) filter for streaming sensor and communication data. Its folded datapath uses four multiplication operations rather than eight, without changing the mathematical response for symmetric coefficients.

> Status: AI-assisted RTL engineering portfolio prototype. No FPGA board deployment, physical timing closure, or power measurement is claimed. See Actions for executed simulation and synthesis results.

## Architecture

```mermaid
flowchart LR
  A[16-bit signed input] --> B[7-sample history]
  A --> C[4 symmetric pair sums]
  B --> C
  C --> D[4 signed multipliers]
  D --> E[35-bit accumulation]
  E --> F[Q15 shift and saturation]
  F --> G[Elastic output register]
  G --> H[16-bit output]
```

| Design parameter | Value |
|---|---|
| Input / output | Signed 16-bit Q1.15 |
| Filter length | 8 taps |
| Coefficients | Four configurable signed Q1.15 symmetric pairs |
| Pair sum / product / accumulator | 17 / 33 / 35 bits |
| Throughput | 1 accepted sample per cycle when both endpoints ready |
| Interface latency | 1 clock cycle to registered output |
| Backpressure | Ready/valid; stable output and history during stalls |
| Arithmetic | Arithmetic right shift (floor), signed saturation |
| Default DC gain | 1.0; coefficients sum to 32768 in Q15 |
| Ideal linear phase group delay | 3.5 samples |

The default impulse response is [1024, 3072, 6144, 6144, 6144, 6144, 3072, 1024] / 32768. Pairing the symmetric samples reduces the **architectural multiplication count by 50%** relative to a direct eight-multiplier implementation. This is not a measured FPGA resource or timing reduction. The combinational multiply-accumulate may require deeper pipelining at aggressive clock targets.

## Reproduce

Install Icarus Verilog, Yosys and Node.js using your system package manager. On Ubuntu:

```bash
iverilog -g2012 -s tb_fir_stream -o fir_sim fir_stream.sv tb_fir_stream.sv
vvp fir_sim
yosys -s synth.ys
node reference.js
```

View `fir_stream.vcd` in GTKWave. GitHub Actions executes simulation, generic synthesis and the independent software reference, retaining the VCD, synthesis log and response CSV as artifacts.

## Verification strategy

The self-checking testbench compares each accepted output against a direct eight-tap convolution scoreboard, independently of the folded RTL. A second high-gain instance exercises saturation in both directions. The test drives 256 transactions with impulse, positive and negative full-scale, pseudorandom values, bubbles and downstream backpressure. Assertions check ordering, output stability, saturation coverage and complete delivery. The reference script separately checks mathematical impulse response, unity gain and Nyquist rejection.

## Interface contract

Input transfer occurs on a rising edge when `in_valid && in_ready`; output transfer occurs on `out_valid && out_ready`. Hold input and valid stable until transfer; a blocked output is retained until accepted. Synchronous active-high reset clears history and invalidates output. Inputs are accepted only outside reset. This design does not cross clock domains.

## Interview discussion

- Why signed fixed-point arithmetic needs explicit guard bits.
- How symmetry trades additions for fewer multiplications.
- How to insert pipeline stages without violating the ready/valid contract.
- Why cycle throughput differs from post-route maximum clock frequency.
- How to map the arithmetic to DSP blocks and perform board-specific timing and power analysis.

## Extensions

Add a pipelined adder tree and skid buffers, coefficient reload, AXI4-Stream integration, target-specific constraints and physical hardware validation. Generic synthesis reports are not vendor-specific LUT, DSP, timing or power data.

