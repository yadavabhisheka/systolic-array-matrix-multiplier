# Specification: 4×4 Weight-Stationary Systolic Array

## Module identification

-   **Module:** `systolic_array_4x4`
-   **File:** `systolic_array_4x4.sv`
-   **Child module:** `processing_element` × 16
-   **Category:** Computational datapath
-   **Configuration:** 4 rows × 4 columns

## 1.1 Purpose

The 4×4 systolic array performs matrix multiplication using 16
processing elements (PEs) arranged in a two-dimensional grid.

It accepts signed INT8 activations and signed INT8 weights, performs
multiplication and INT32 accumulation, and produces partial sums or
completed output values according to the specified dataflow.

The array uses a weight-stationary architecture in which each PE retains
its assigned weight locally while activations are reused during
computation.

## 1.2 Functional Requirements

  -----------------------------------------------------------------------
                                        ID Requirement
  ---------------------------------------- ------------------------------
                                         1 The array shall contain
                                           exactly 16 processing elements
                                           (PEs) arranged in four rows
                                           and four columns.

                                         2 Each PE shall support signed
                                           INT8 × INT8 multiplication.

                                         3 Each multiplication shall
                                           produce a signed 16-bit
                                           product.

                                         4 The product shall be
                                           sign-extended to 32 bits
                                           before accumulation.

                                         5 Each PE shall retain its
                                           loaded weight during
                                           computation.

                                         6 Activations shall propagate
                                           horizontally between PEs
                                           according to the specified
                                           timing.

                                         7 Partial sums shall follow the
                                           defined vertical dataflow
                                           path.

                                         8 The array shall support
                                           weight-loading and
                                           computation-enable controls.

                                         9 The array shall have
                                           deterministic reset and
                                           initialization behavior.

                                        10 The array shall produce
                                           mathematically correct results
                                           for all supported inputs and
                                           operating conditions.
  -----------------------------------------------------------------------

## 1.3 Data Formats

  Quantity               Width Interpretation
  ------------------ --------- ------------------------------
  Activation            8 bits Signed two's-complement
  Weight                8 bits Signed two's-complement
  Product              16 bits Signed multiplication result
  Partial sum          32 bits Signed accumulator
  PE count                  16 Fixed
  Array dimensions       4 × 4 Fixed physical array

For example:

\[ (-3)`\times 5`{=tex}=-15 \]

The product is sign-extended and added to the 32-bit partial sum:

\[ P\_{`\text{next}`{=tex}}=P\_{`\text{current}`{=tex}}+
`\operatorname{signextend}`{=tex}\_{32}(A`\times `{=tex}B) \]

The accumulator overflow policy must be specified. The design must
define whether arithmetic uses ordinary 32-bit two's-complement
wraparound or whether overflow is detected and reported.

## 1.4 Interface Specification

The following are logical interface requirements. Exact signal names and
bus organization will be finalized before implementation.

  ---------------------------------------------------------------------------
  Signal group       Direction                         Width Purpose
  ------------------ ----------------- --------------------- ----------------
  `clk`              Input                                 1 Clock

  `reset`            Input                                 1 Reset control

  `enable`           Input                                 1 Enables defined
                                                             compute
                                                             operations

  `load_weight`      Input                                 1 Enables PE
                                                             weight loading

  `weight_in`        Input                    Per PE: 8 bits Supplies weights
                                                             to the
                                                             corresponding
                                                             PEs

  `activation_in`    Input                        4 × 8 bits Supplies
                                                             activation
                                                             values to the
                                                             array

  `activation_out`   Internal/output          Per PE: 8 bits Propagates
                                                             activations
                                                             horizontally

  `ps_in`            Input                       4 × 32 bits Initial or
                                                             incoming partial
                                                             sums

  `ps_out`           Output                      4 × 32 bits Partial sums
                                                             leaving the
                                                             defined
                                                             accumulation
                                                             path

  `result_valid`     Output                    To be defined Indicates when
                                                             output data is
                                                             valid
  ---------------------------------------------------------------------------

The `weight_in` and partial-sum ports are shown as logical groups. The
final RTL interface may use individual ports, packed vectors, or
unpacked arrays, depending on the selected SystemVerilog conventions.

**Open interface decision:** Specify whether the array contains internal
accumulators, forwards partial sums between PEs, or uses a combination
of both. This determines the final port list and timing.

## 1.5 Timing Requirements

-   All sequential PE operations shall follow the specified active clock
    edge.
-   The activation delay between adjacent columns shall be defined.
-   The partial-sum transfer delay between adjacent rows shall be
    defined.
-   Weight loading and computation shall have explicitly defined control
    priority.
-   The number of cycles from the first accepted operand to valid output
    shall be established in the timing specification.
-   The array shall not overwrite a required partial sum before that
    value has been consumed.

A cycle-by-cycle timing table shall be completed before RTL development.

## 1.6 Reset Requirements

The specification shall define:

-   Reset polarity.
-   Synchronous or asynchronous reset behavior.
-   Whether reset clears accumulator registers.
-   Whether reset clears weight registers.
-   Whether output-valid signals are cleared.
-   Whether the array must be reloaded with weights after reset.

The proposed behavior is to clear accumulation state and invalidate
outputs on reset. The precise weight-register reset behavior remains to
be finalized.

## 1.7 Corner Cases

-   Positive and negative operands.
-   Zero activations and zero weights.
-   Maximum and minimum signed INT8 values.
-   Negative multiplication results.
-   Repeated accumulation.
-   Back-to-back computation sequences.
-   Reset during computation.
-   Invalid or incomplete input sequences.
-   Accumulator overflow.
-   Loading weights while computation is active.
