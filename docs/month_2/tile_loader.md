# Specification: Tile Loader / Skew / Padding Logic

## Module identification

-   **Module:** `tile_loader`
-   **File:** `tile_loader.sv`
-   **Subsystem:** Compute and on-chip storage
-   **Interfaces:** Tile buffers, controller and systolic array

## 1.1 Purpose

The tile loader reads matrix data from on-chip storage and prepares
operands for the 4×4 systolic array.

It is responsible for organizing tile data, applying the required
activation skew, handling incomplete edge tiles, and ensuring that only
valid matrix elements contribute to the final result.

The module does not decide the overall execution sequence; that is the
responsibility of the tile controller.

## 1.2 Functional Requirements

  -----------------------------------------------------------------------
                                        ID Requirement
  ---------------------------------------- ------------------------------
                                         1 The tile loader shall read
                                           activation and weight operands
                                           from their designated tile
                                           buffers.

                                         2 The tile loader shall extract
                                           the correct tile based on the
                                           configured matrix dimensions
                                           and tile indices.

                                         3 The tile loader shall supply
                                           operands in the order required
                                           by the systolic array.

                                         4 The tile loader shall delay
                                           activation rows according to
                                           the defined skew schedule.

                                         5 The tile loader shall apply
                                           zero padding to incomplete
                                           edge tiles when required.

                                         6 The tile loader shall track
                                           valid matrix dimensions and
                                           suppress invalid padded
                                           outputs.

                                         7 The tile loader shall prevent
                                           invalid padded elements from
                                           being committed as valid
                                           output elements.

                                         8 The tile loader shall respect
                                           storage read latency and
                                           buffer availability.

                                         9 The tile loader shall report
                                           completion and errors through
                                           the defined interface.

                                        10 The tile loader shall support
                                           the tile controller's
                                           handshake for loading and
                                           advancing tiles.
  -----------------------------------------------------------------------

## 1.3 Parameters and Configuration

  Parameter      Meaning                                   Initial decision
  -------------- ----------------------------------------- ------------------
  `ARRAY_ROWS`   Physical array row count                  4
  `ARRAY_COLS`   Physical array column count               4
  `DATA_WIDTH`   Activation/weight width                   8 bits
  `PS_WIDTH`     Partial-sum width                         32 bits
  `M`            Matrix A and C row dimension              Configurable
  `N`            Matrix B and C column dimension           Configurable
  `K`            Shared matrix dimension                   Configurable
  `TILE_M`       Rows processed per output tile            Maximum 4
  `TILE_N`       Columns processed per output tile         Maximum 4
  `TILE_K`       Reduction elements processed per K tile   Maximum 4

These are logical parameters; supported maximum dimensions and exact
configuration encoding must be established.

## 1.4 Interface Specification

  -----------------------------------------------------------------------
  Signal group            Direction               Purpose
  ----------------------- ----------------------- -----------------------
  `clk`, `reset`          Input                   Clock and reset

  `load_start`            Input                   Request to prepare the
                                                  next tile

  `tile_m`, `tile_n`,     Input                   Current tile indices
  `tile_k`                                        

  `M`, `N`, `K`           Input                   Matrix dimensions

  `a_mem_addr`            Output                  Activation-buffer read
                                                  address

  `b_mem_addr`            Output                  Weight-buffer read
                                                  address

  `a_mem_data`            Input                   Activation-buffer data

  `b_mem_data`            Input                   Weight-buffer data

  `mem_read_enable`       Output                  Requests storage reads

  `tile_valid`            Output                  Indicates prepared tile
                                                  data is valid

  `tile_ready`            Input                   Indicates the receiving
                                                  datapath can accept
                                                  data

  `compute_start`         Output                  Signals the start of a
                                                  prepared computation

  `tile_done`             Output                  Indicates the
                                                  tile-loading operation
                                                  is complete

  `error`                 Output                  Indicates a defined
                                                  loading/configuration
                                                  error
  -----------------------------------------------------------------------

The final port list must specify how the module selects between
ping-pong buffers and how it receives BRAM read-valid information.

## 1.5 Tile Extraction

For matrices

\[
A\_{M`\times `{=tex}K}`\times `{=tex}B\_{K`\times `{=tex}N}=C\_{M`\times `{=tex}N}
\]

the physical array can process up to a 4×4 output tile and up to four
reduction elements per K tile.

For example, if (M=6), (N=5), and (K=7), the loader must handle:

-   Partial tiles at the bottom edge of A and C.
-   Partial tiles at the right edge of B and C.
-   A final K tile with fewer than four valid reduction elements.

The loader must not treat padding as real matrix data when determining
output validity.

## 1.6 Skewing Requirements

For the selected horizontal activation flow, row (r) is proposed to be
delayed by (r) cycles relative to row zero, subject to confirmation of
the final timing convention.

  Activation row     Proposed initial skew
  ---------------- -----------------------
  Row 0                           0 cycles
  Row 1                            1 cycle
  Row 2                           2 cycles
  Row 3                           3 cycles

This creates the diagonal input wavefront expected by the systolic
array.

The exact timing must be consistent with the array's PE update
semantics. Input skew alone must not be assumed sufficient if the
selected partial-sum path requires additional alignment.

## 1.7 Padding Requirements

When the final tile contains fewer than four valid elements along a
dimension:

-   Supply zeros for invalid operand positions where required.
-   Track the actual number of valid rows, columns, and reduction
    elements.
-   Prevent padded rows or columns from being written as valid output
    elements.
-   Ensure padding does not corrupt partial sums accumulated from
    previous K tiles.

For example, a tile with two valid rows may use zero-padded rows three
and four, but only the two valid rows may be committed to C.

## 1.8 Timing and Reset

The specification shall define:

-   Number of cycles from load request to first valid operand.
-   BRAM read latency and address/data alignment.
-   Skew pipeline latency.
-   The meaning of `tile_valid` and whether it remains asserted under
    backpressure.
-   Whether tile loading may overlap computation.
-   Reset behavior for internal counters and pipeline-valid state.

The loader must not advance its read indices while an operand is stalled
unless it has a separate mechanism to preserve that operand.
