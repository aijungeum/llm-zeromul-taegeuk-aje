# llm-zeromul-taegeuk-aje

* [한국어 (`README_ko.md`)](./README_ko.md)  

**Taegeuk Dual-Radix (16⁴ x 3³) & 2.25 (9/4) Boundary Dynamics-Based Encryption-Inference Integrated Zero-MUL 1.58-Bit AI Accelerator and 64-PE Secure SoC**

* **Author:** KYG (aijungeum@gmail.com)
* **Affiliation:** [AiJungEum Research](https://aijungeum.com)
* **Repository:** https://github.com/aijungeum/llm-zeromul-taegeuk-aje  
* **Date:** December 8, 2026

* **Papers:** [한국어 논문](./PAPER_LLM_ZEROMUL_TAEGEUK_AJE_KO.md) | [English Paper](./PAPER_LLM_ZEROMUL_TAEGEUK_AJE_EN.md)
---

## Overview

This repository presents the software (**Rust 2024**) and silicon hardware (**SystemVerilog RTL**) implementation of an ultra-low-bit (1.58-bit ternary, weights in `{-1, 0, +1}`) LLM inference engine built on **Taegeuk Dual-Radix (16⁴ x 3³)** and **2.25 (9/4) floor boundary dynamics**.

Unlike conventional balanced ternary architectures (e.g., BitNet) that expose plaintext weights in RAM and suffer from radix-conversion bottlenecks or quantization mode collapse, this engine achieves **Zero-Overhead In-Memory Decryption (Encryption-Inference Integration)** and **Zero-Memory-Overhead Dual-Mode Inference** with **0 hardware multipliers (Zero-MUL)** and **0 dividers (Zero-DIV)**.

### Key Innovations
* **95.1% Bit-Packing Efficiency (9.00x Compression):** Compresses 9 balanced trits (`3^9 = 19,683`) into a single 15-bit supersymbol, packing 72 trits into a 128-bit register (reducing a 70B LLM footprint from ~140 GB to ~15.5 GB).
* **100% Multiplier-Free & Divider-Free (Zero-MUL):** Replaces all runtime multiplication and division with a Canonical Signed Digit (CSD) Barrett reduction unpacker and a constant-time SWAR S-Box.
* **0-Cycle Inline Decryption (IP Protection):** Partitions weights across 4 spatial phase arms (`W, X, Y, Z`) with nonlinear rotate-XOR diffusion and 128-bit row session keys (`row_key`). Plaintext weights never touch system RAM.
* **Zero-Cost Dual-Mode Polarity Inversion:** Switches between forward (`rho = +1`) and phase-inverted (`rho = -1`) inference via a single control bit with 0 bytes of extra memory.
* **64-PE Secure Systolic SoC (`taegeuk_npu_top_64pe`):** Delivers **4.608 TOPS @ 500 MHz** using **0 DSP slices**, complete with single-cycle hardware security zeroization (`zeroize_req`).

---

## Comparison vs. Conventional 1.58-Bit Ternary

| Feature | Conventional Balanced Ternary (BitNet) | Taegeuk Dual-Radix (16⁴ x 3³, This Work) | Engineering Advantage |
| :--- | :--- | :--- | :--- |
| **Radix-Bus Alignment** | Base-3 (`3^k`) vs. Binary (`2^n`) mismatch causes bit waste or division stalls | `3^3` (temporal) x `16^4` (spatial) coupling with `9/4` (2.25) balance ratio | 1:1 alignment with 128-bit silicon bus and 4-way systolic PE |
| **Mode Collapse Defense** | Weights frequently skew to `0`, causing dead neurons | `2.25 (9/4)` floor boundary (`r_floor`) enforces energy lower bound | Prevents entropy collapse at ultra-low bitwidths |
| **Chip & Model Security** | Plaintext storage vulnerable to RAM dumps and DPA attacks | 4-phase-arm (`W,X,Y,Z`) diffusion + 128-bit session key inline decryption | Concurrent encryption-inference (+0.049 ms SW / 0-cycle ASIC) |
| **Multi-Mode Inference** | Static single path (requires 2x memory for dual-mode) | Temporal polarity bit (`rho in {+1, -1}`) control | Phase-inverted dual-mode inference with 0 bytes extra RAM |

---

## Hardware Architecture (64-PE Secure SoC)

```text
[Encrypted Weights W_enc (128-bit)] + [Session Key K_128]
         |
         v  (0-Cycle 4-Phase-Arm Inverse Diffusion XOR Wiring: Zero Plaintext Registers)
[8x Parallel 15-bit CSD Multiplier-Free Unpacker (0 DSP Slices)]
         |  (24x Base-27 Symbols)
         v
[24x Combinational Logic SWAR S-Box] --> [Polarity Inversion Control (rho_invert)]
         |  (72x 2-bit Control Codes)
         v
[72x Zero-MUL Gating Units] <-- [72x INT8 Activation Broadcast]
         |
         v
[2-Stage Pipelined Adder Tree] --> [4-Phase-Arm (W,X,Y,Z) Systolic Accumulator + Single-Cycle Zeroize]
```

---

## Benchmark & Verification Results

### 1. Software Benchmark (Rust 2024 on 36-Core Apple Silicon)
* **Test Workload:** Llama-3 8B-scale hidden layer (`4,096 x 4,032` = 16,515,072 parameters, 100-iteration average)

| Metric | Standard FP16 / Uncompressed | Taegeuk Dual-Radix Engine | Result & Impact |
| :--- | :--- | :--- | :--- |
| **Layer Memory Size** | 33.03 MB | **3.67 MB** | **9.00x Compression** (95.1% bit efficiency) |
| **70B LLM Capacity** | ~140.0 GB | **~15.5 GB** | Fits inside single on-device memory |
| **Plaintext Zero-MUL Kernel** | 0.120 ms (Uncompressed SDOT) | **0.400 ms (82.50 GOPS)** | Real-time 9x unpacking & constant-time execution |
| **Crypto-Inference Kernel** | Separate AES decryption required | **0.449 ms (73.59 GOPS)** | Only **0.049 ms** inline decryption overhead |
| **Dual-Mode Polarity (`rho=-1`)** | Extra model copy required | **0 Bytes** extra memory | 100% bit-exact match across all 4,096 neurons |
| **1-Bit Wrong Key Attack** | Plaintext exposed in RAM | Complete output randomization | **0 bytes** of plaintext weights stored in RAM |

### 2. Silicon RTL Simulation (Verilator 5.054 @ 500 MHz)

| Target Module | Verification Scenario | Expected | RTL Measured | Status |
| :--- | :--- | :---: | :---: | :--- |
| `taegeuk_pe_72trit` | Single 72-trit dot product on 128-bit word (`0x007C...CBE19`, 35 ns) | -2 | -2 | **PASS (100% Match)** |
| `taegeuk_npu_top_64pe` | 0-cycle decryption (`rho=+1`) + polarity-inverted (`rho=-1`) cancellation | 0 | 0 | **PASS (100% Match)** |
| `taegeuk_npu_top_64pe` | Single-cycle hardware security zeroization via `zeroize_req` (21 ns) | 0 | 0 | **PASS (Complete Zeroize)** |
| **Synthesis & Peak Throughput** | 64-PE secure array operating @ 500 MHz | 0 Multipliers | **0 DSPs / 4.608 TOPS** | **Synthesis-Ready** |


---

## References

1. KYG, *"Study on Taegeuk Dual-Radix (16⁴ x 3³) Phase Convergence and 2.25 (9/4) Exponential Floor Boundary: From 4D Prime Dynamics to Constant-Time MDS Sponge Hash"*, AiJungEum Research, November 29, 2026.
2. KYG, *"Study on Asymmetric Defensive 512-Bit Constant-Time Sponge Hash (Taegeuk Dual-Radix Sponge) for Bitcoin Post-Quantum Transition"*, AiJungEum Research, December 4, 2026.


## License
Source code is licensed under the MIT License.
