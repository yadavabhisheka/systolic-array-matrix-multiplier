# Design Specification
## Optimized Weight-Stationary MAC / Processing Element (PE)
**Document type:** Hardware Design Specification  
**Design block:** Multiply-Accumulate Processing Element  
**Version:** 1.0  
**HDL target:** Verilog HDL  
**Implementation target:** FPGA (AMD/Xilinx Zynq-7000)  
**Data format:** Signed INT8 operands, signed INT32 accumulation

---

## 1. Introduction

### 1.1 Purpose

This document specifies the architecture and functional requirements of an optimized weight-stationary Multiply-Accumulate (MAC) Processing Element (PE).

The PE performs signed multiplication and accumulation while supporting:

- Weight-stationary operation.
- Signed INT8 multiplication.
- INT32 partial-sum accumulation.
- Zero-aware MAC operation.
- Operand isolation to reduce unnecessary switching activity.
- Registered activation forwarding.
- Valid-signal propagation.
- Synchronous reset and accumulator clearing.

The design is intended to operate independently as a standalone hardware block and later be instantiated within a systolic array.

### 1.2 Functional objective

The fundamental MAC operation is:

```math
ACC_{next}=ACC_{in}+(A\times W)
```

Where:

- $`A`$ = signed 8-bit activation.
- $`W`$ = signed 8-bit weight.
- $`ACC_{in}`$ = signed 32-bit incoming partial sum.
- $`ACC_{next}`$ = signed 32-bit accumulated result.

The weight is stored locally and reused for multiple activation inputs.

### 1.3 Design scope

Included:

1. Weight storage.
2. Weight-valid tracking.
3. Zero detection.
4. MAC activation logic.
5. Operand isolation.
6. Signed 8×8 multiplier.
7. Product sign extension.
8. 32-bit accumulation.
9. Partial-sum output register.
10. Activation and valid forwarding registers.
11. Reset and pipeline-clear control.

Excluded:

- Matrix input buffers.
- Ping-pong buffer management.
- Tile loading and scheduling.
- Complete systolic-array interconnection.
- AXI interfaces and DMA.
- DDR memory interface.
- ReLU output processing.

---

## 2. Architectural Overview

### 2.1 Functional architecture

The PE consists of three principal datapaths:

**A. Weight datapath**
- Receives a signed INT8 weight.
- Stores it in a local register.
- Maintains a weight-valid flag.
- Supplies the stored weight to the multiplier.

**B. MAC datapath**
- Receives the activation and stored weight.
- Detects zero operands.
- Isolates multiplier inputs when computation is inactive.
- Performs signed multiplication.
- Extends the product to 32 bits.
- Adds the incoming partial sum.
- Registers the result.

**C. Forwarding datapath**
- Registers the incoming activation.
- Registers its corresponding valid signal.
- Forwards both signals to the next PE.

### 2.2 Block-level signal flow

```text
                   CONTROL
              clk, rst, weight_load
                  mac_enable
                  acc_clear
                      |
                      v
             +------------------+
weight_in -->| Weight Register  |
             |     (8-bit)      |
             +------------------+
                      |
                      v
activation_in --> Zero Detection
                      |
                      v
              MAC Active Logic
                      |
                      v
             Operand Isolation
                 |        |
                 v        v
             A_isolated W_isolated
                 |        |
                 +---+----+
                     |
                     v
              Signed Multiplier
                  8 x 8
                     |
                     v
              Product (16-bit)
                     |
                     v
                Sign Extend
                   16 -> 32
                     |
                     v
acc_in (32-bit) --> 32-bit Adder
                     |
                     v
             Accumulator Register
                     |
                     v
                acc_out (32-bit)

activation_in --> Activation Register --> activation_out
valid_in ------> Valid Register -------> valid_out
```

The multiplier and adder form a combinational arithmetic path between the input interface and the accumulator output register.

---

## 3. Interface Specification

### 3.1 Input signals

| Signal | Width | Type | Description |
|---|---:|---|---|
| clk | 1 | Logic | Rising-edge clock |
| rst | 1 | Logic | Synchronous active-high reset |
| weight_load | 1 | Logic | Loads a new weight |
| weight_in | 8 | Signed | Incoming weight |
| mac_enable | 1 | Logic | Enables MAC computation |
| valid_in | 1 | Logic | Indicates a valid activation transaction |
| activation_in | 8 | Signed | Incoming activation |
| acc_in | 32 | Signed | Incoming partial sum |
| acc_clear | 1 | Logic | Clears the partial-sum pipeline |

### 3.2 Output signals

| Signal | Width | Type | Description |
|---|---:|---|---|
| activation_out | 8 | Signed | Registered activation output |
| valid_out | 1 | Logic | Registered validity indication |
| acc_out | 32 | Signed | Registered partial-sum output |

### 3.3 Internal signals

| Signal | Width | Description |
|---|---:|---|
| weight_reg | 8 | Locally stored weight |
| weight_valid | 1 | Indicates that a weight has been loaded |
| zero_detect | 1 | Indicates that either operand is zero |
| mac_active | 1 | Final MAC execution condition |
| mul_a | 8 | Isolated activation operand |
| mul_w | 8 | Isolated weight operand |
| product | 16 | Signed multiplication result |
| product_ext | 32 | Sign-extended product |
| acc_next | 32 | Combinational accumulation result |

---

## 4. Functional Circuit Specifications

### 4.1 Weight Register

**Purpose:** Store one weight locally so that it can be reused across multiple activation transactions.

**Specifications:**
- Width: 8 bits.
- Signed two's-complement representation.
- Load control: `weight_load`.
- Reset value: zero.
- Separate `weight_valid` flag.

**Operation:**

```math
weight\_reg \leftarrow weight\_in
```

When `weight_load` is asserted, the incoming weight is stored at the active clock edge.

The weight remains unchanged during normal MAC operation.

The `weight_valid` flag becomes one after a successful load and is cleared by reset.

A loaded zero weight is still a valid weight.

### 4.2 Zero Detection

**Purpose:** Detect zero operands before activating the multiplier.

```math
zero\_detect=(A=0)\lor(W=0)
```

The zero detector examines:
- Incoming activation.
- Stored weight.

If either operand is zero, the multiplication result is mathematically zero.

### 4.3 MAC Active Logic

The multiplier should operate only when all required conditions are satisfied.

```math
\begin{aligned}
mac\_active ={}& mac\_enable\\
&\land valid\_in\\
&\land weight\_valid\\
&\land \neg zero\_detect
\end{aligned}
```

This prevents unintended multiplication when:
- The activation is invalid.
- MAC operation is disabled.
- No weight has been loaded.
- Either operand is zero.

### 4.4 Operand Isolation

**Purpose:** Reduce unnecessary switching activity in the multiplier datapath.

The isolated operands are:

```math
mul\_a =
\begin{cases}
activation\_in & mac\_active=1\\
0 & mac\_active=0
\end{cases}
```

```math
mul\_w =
\begin{cases}
weight\_reg & mac\_active=1\\
0 & mac\_active=0
\end{cases}
```

The isolated operands are supplied to the multiplier.

This technique reduces switching at the multiplier inputs during inactive or zero-operand operations. Actual power savings must be confirmed through implementation and power analysis.

### 4.5 Signed Multiplier

**Purpose:** Multiply two signed INT8 operands.

```math
product=mul\_a\times mul\_w
```

Input widths:

- Activation: 8 bits.
- Weight: 8 bits.

Output width:

- Product: 16 bits.

The multiplier must use signed two's-complement arithmetic.

Operand range:

```math
-128\le A,W\le127
```

Product range:

```math
-16256\le A\times W\le16384
```

### 4.6 Product Sign Extension

The signed 16-bit product is extended to 32 bits.

```math
product\_ext=
\{\underbrace{product[15],\ldots,product[15]}_{16\ bits},
product[15:0]\}
```

Sign extension is required to preserve the negative value during accumulation.

Example:

```text
16-bit product:  1111_1111_1110_0010
Decimal value:   -30

32-bit extension:
11111111_11111111_11111111_11100010

Decimal value:   -30
```

### 4.7 Accumulation Adder

**Purpose:** Add the extended product to the incoming partial sum.

```math
acc\_next=acc\_in+product\_ext
```

The adder is 32 bits wide.

When MAC operation is inactive, the incoming partial sum is forwarded unchanged:

```math
acc\_next=acc\_in
```

The default overflow behavior is 32-bit two's-complement wraparound. Saturation arithmetic is not included in this version.

### 4.8 Accumulator Register

**Purpose:** Register the output of the accumulation datapath.

The register is updated on the rising edge of the clock.

During normal operation:

```math
acc\_out\leftarrow acc\_next
```

During reset or accumulator clear:

```math
acc\_out\leftarrow0
```

The register creates a one-cycle registered partial-sum path.

### 4.9 Activation Forwarding Register

**Purpose:** Forward activation data to the next PE in a systolic array.

```math
activation\_out\leftarrow activation\_in
```

The activation output is registered on the rising edge of the clock.

The forwarded activation must correspond to the same transaction as the forwarded valid signal.

### 4.10 Valid Forwarding Register

**Purpose:** Indicate whether the forwarded activation belongs to a valid transaction.

```math
valid\_out\leftarrow valid\_in
```

The valid register is cleared during reset, accumulator clear and weight-loading configuration cycles.

This PE uses a fixed-latency pipeline and does not implement backpressure or ready/valid handshaking.

---

## 5. Control and Priority Specification

The following priority must be maintained:

| Priority | Condition | Weight | Accumulator | Activation output | Valid output |
|---:|---|---|---|---|---|
| 1 | rst | Clear | Clear | Clear | 0 |
| 2 | acc_clear | Hold | Clear | Clear | 0 |
| 3 | weight_load | Load | Pass through | 0 | 0 |
| 4 | Normal operation | Hold | MAC or pass-through | Register input | Register input |

### Control requirements

1. Reset has the highest priority.
2. Accumulator clear must not erase the stored weight.
3. Weight loading must suppress MAC computation.
4. The controller must avoid valid compute transactions during weight loading.
5. Normal operation must propagate activation and valid signals together.
6. An inactive MAC must not corrupt the partial sum.

---

## 6. Timing and Pipeline Specification

The MAC uses a single rising-edge clock domain.

### 6.1 Pipeline behavior

The multiplier and adder are combinational.

The accumulator, activation and valid outputs are registered.

```text
                COMBINATIONAL
             +-------------------+
activation ->| Zero detect       |
weight ----->| Operand isolation |
             | Multiplier        |
acc_in ----->| Sign extension    |
             | 32-bit adder      |
             +-------------------+
                       |
                       v
                  CLOCK EDGE
                       |
             +-------------------+
             | Output registers  |
             +-------------------+
                  |     |     |
                  v     v     v
                acc_out act_out valid_out
```

### 6.2 Latency

- Arithmetic output latency: one rising clock edge.
- Activation forwarding latency: one rising clock edge.
- Valid forwarding latency: one rising clock edge.
- Initiation interval: one clock cycle under continuous valid input and no stalls.

The multiplier and adder must meet the clock period as a combined combinational path.

---

## 7. Example Functional Operation

Assume:

```math
W=-3
```

Three activation transactions are applied.

| Cycle | Activation | Product | Incoming ACC | Outgoing ACC |
|---:|---:|---:|---:|---:|
| 1 | 4 | -12 | 0 | -12 |
| 2 | 2 | -6 | -12 | -18 |
| 3 | -1 | +3 | -18 | -15 |

Final result:

```math
ACC=-15
```

The same stored weight is reused in all three transactions.

For a zero activation or zero weight, the multiplier operands are isolated and the partial sum passes through unchanged.

---

## 8. Expected Synthesized Hardware

The RTL is expected to infer the following hardware structures.

| Component | Expected implementation |
|---|---|
| Weight register | 8 flip-flops |
| Weight-valid register | 1 flip-flop |
| Accumulator register | 32 flip-flops |
| Activation output register | 8 flip-flops |
| Valid output register | 1 flip-flop |
| Signed multiplier | One 8×8 multiplier |
| Accumulation unit | One 32-bit adder |
| Zero detector | Comparator/reduction logic |
| Operand isolation | Combinational gating or mux logic |
| Control | Combinational control logic |

**Expected explicitly required register count: 50 flip-flops.**

This is an architectural estimate. Actual synthesis can optimize or restructure the circuit.

### 8.1 FPGA resource expectations

The Vivado synthesis report should be examined for:

- Slice LUTs.
- Slice registers.
- DSP48E1 blocks.
- CARRY4 blocks.
- Timing and critical-path information.

The multiplier may map to DSP48E1 resources or LUT logic depending on synthesis optimization and implementation constraints.

The 32-bit adder may use FPGA carry-chain resources.

No fixed LUT, DSP or maximum-frequency result is guaranteed before synthesis.

---

## 9. Verification Requirements

The standalone PE must be verified before array integration.

| Test ID | Test scenario | Expected behavior |
|---|---|---|
| TC01 | Synchronous reset | All resettable registers cleared |
| TC02 | Weight loading | Correct weight stored |
| TC03 | Weight validity | Invalid before load, valid after load |
| TC04 | Positive operands | Correct positive product |
| TC05 | Negative activation | Correct signed result |
| TC06 | Negative weight | Correct signed result |
| TC07 | Both operands negative | Correct positive result |
| TC08 | Zero activation | Accumulator unchanged |
| TC09 | Zero weight | Accumulator unchanged |
| TC10 | Invalid activation | No multiplication |
| TC11 | MAC disabled | Partial sum passes through |
| TC12 | Accumulator clear | Accumulator and valid pipeline cleared |
| TC13 | Weight stationary | Multiple activations reuse stored weight |
| TC14 | Weight reload | New weight replaces previous weight |
| TC15 | Maximum positive product | Correct arithmetic |
| TC16 | Minimum signed product | Correct arithmetic |
| TC17 | Accumulator overflow | Matches defined 32-bit wraparound |
| TC18 | Continuous transactions | Correct one-cycle pipeline behavior |

A self-checking testbench should compare DUT outputs against a software reference calculation and report all mismatches.

---

## 10. Design Constraints and Assumptions

1. The design uses one clock domain.
2. Reset is synchronous and active-high.
3. Arithmetic uses signed two's-complement representation.
4. The weight is stored locally.
5. The multiplier is 8×8 signed.
6. The accumulation datapath is 32 bits.
7. Zero-aware operation does not skip clock cycles.
8. No dynamic clock gating is used.
9. No backpressure interface is implemented.
10. Accumulator overflow wraps around in this version.
11. The MAC accepts one transaction per cycle under the specified fixed-latency schedule.
12. The PE is intended for later connection to neighboring PEs.

---

## 11. Implementation Plan

| Phase | Task | Deliverable |
|---|---|---|
| 1 | Define module ports and data types | PE interface |
| 2 | Implement weight storage | Weight register |
| 3 | Implement signed multiplier | Multiplication datapath |
| 4 | Implement zero detection | Zero-aware control |
| 5 | Implement operand isolation | Isolated multiplier inputs |
| 6 | Implement sign extension and adder | Arithmetic datapath |
| 7 | Implement accumulator register | Registered partial sum |
| 8 | Implement activation and valid forwarding | Pipeline outputs |
| 9 | Create self-checking testbench | Verification results |
| 10 | Simulate and inspect waveforms | Functional validation |
| 11 | Run Vivado synthesis | Resource utilization |
| 12 | Review timing and power estimates | Implementation report |

---

## 12. Acceptance Criteria

The PE is considered functionally complete when:

- All arithmetic operations produce correct signed results.
- Weight storage and reload work correctly.
- Weight validity is handled correctly.
- Zero operands do not modify the partial sum.
- Operand isolation behaves as specified.
- Invalid inputs do not trigger multiplication.
- Accumulator clear and reset work correctly.
- Activation and valid forwarding remain aligned.
- All self-checking tests pass.
- Vivado synthesis completes without errors.
- Timing and utilization reports are reviewed.

**Final design definition:** A registered, weight-stationary, signed INT8 × INT8 MAC Processing Element with INT32 accumulation, zero-aware execution, multiplier operand isolation, and registered activation/valid forwarding.
