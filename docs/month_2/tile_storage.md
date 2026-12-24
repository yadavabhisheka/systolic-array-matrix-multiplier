# Specification: BRAM / Register Tile Storage

## Module identification

-   **Logical module:** `tile_storage`
-   **Suggested file:** `tile_storage.sv`
-   **Subsystem:** Compute and on-chip storage
-   **Implementation:** Inferred BRAM and/or registers

## 1.1 Purpose

The tile storage subsystem stores activation tiles, weight tiles, and
INT32 partial sums or completed output tiles.

It provides controlled access to the tile loader, systolic array, and
output-management logic. It also supports ping-pong buffering so that
one buffer can be prepared while another is being consumed, where the
implementation permits concurrent access.

This is specified as one logical subsystem with separate A, B, and C
storage resources. The final RTL may use three submodules or a shared
storage module with separately managed memory banks.

## 1.2 Functional Requirements

  -----------------------------------------------------------------------
                                        ID Requirement
  ---------------------------------------- ------------------------------
                                         1 The storage subsystem shall
                                           store activation data in
                                           signed INT8 format.

                                         2 The storage subsystem shall
                                           store weight data in signed
                                           INT8 format.

                                         3 The storage subsystem shall
                                           store partial sums and output
                                           values in signed INT32 format.

                                         4 The storage subsystem shall
                                           provide separate logical
                                           storage for matrices A, B, and
                                           C.

                                         5 The storage subsystem shall
                                           support ping-pong buffering
                                           for A and B tiles.

                                         6 The storage subsystem shall
                                           provide defined read and write
                                           interfaces for each storage
                                           resource.

                                         7 The storage subsystem shall
                                           prevent unintended writes when
                                           write-enable is inactive.

                                         8 The storage subsystem shall
                                           return read data according to
                                           the specified memory latency.

                                         9 The storage subsystem shall
                                           define behavior for
                                           simultaneous read and write
                                           operations.

                                        10 The storage subsystem shall
                                           preserve partial sums across K
                                           tiles until the corresponding
                                           output is complete.

                                        11 The storage subsystem shall
                                           prevent an active buffer from
                                           being overwritten while its
                                           contents are still required.

                                        12 The storage subsystem shall
                                           provide buffer selection and
                                           availability information to
                                           the control logic.
  -----------------------------------------------------------------------

## 1.3 Memory Organization

The architecture specifies ping-pong A and B buffers and a C/partial-sum
buffer. Exact depths have not yet been finalized.

  -------------------------------------------------------------------------------
  Memory            Data format       Logical           Purpose
                                      organization      
  ----------------- ----------------- ----------------- -------------------------
  A buffer 0        INT8              One A tile        Activation storage

  A buffer 1        INT8              Alternate A tile  Concurrent
                                                        preparation/consumption

  B buffer 0        INT8              One B tile        Weight storage

  B buffer 1        INT8              Alternate B tile  Concurrent
                                                        preparation/consumption

  C buffer          INT32             Output tile or    Accumulation and result
                                      partial-sum       collection
                                      storage           

  PE weight         INT8              One local weight  Hold weights during
  registers                           per PE            computation
  -------------------------------------------------------------------------------

PE weight registers are part of the compute architecture. They do not
necessarily need to be implemented inside the BRAM storage module.

## 1.4 Initial Capacity Requirements

For one maximum-size 4×4 tile:

-   An A tile contains 16 INT8 elements.
-   A B tile contains 16 INT8 elements.
-   A C tile contains 16 INT32 elements.

Therefore, the minimum logical storage per tile is:

  Storage     Capacity per tile
  --------- -------------------
  A                    16 bytes
  B                    16 bytes
  C                    64 bytes

For two A buffers and two B buffers, the total logical capacity is 64
bytes for A and B combined, plus 64 bytes for one C tile, excluding
additional staging registers or FIFO storage.

These are logical payload capacities, not necessarily physical BRAM
sizes. Actual memory allocation depends on the selected word width, BRAM
organization, and whether multiple partial-sum tiles must be retained.

## 1.5 Interface Specification

  -----------------------------------------------------------------------
  Signal group            Direction               Purpose
  ----------------------- ----------------------- -----------------------
  `clk`                   Input                   Storage clock

  `reset`                 Input                   Reset control for
                                                  storage management

  `a_wr_en`               Input                   Enable
                                                  activation-buffer write

  `a_wr_addr`             Input                   Activation write
                                                  address

  `a_wr_data`             Input                   Activation data

  `a_rd_en`               Input                   Enable
                                                  activation-buffer read

  `a_rd_addr`             Input                   Activation read address

  `a_rd_data`             Output                  Read activation data

  `b_wr_en`               Input                   Enable weight-buffer
                                                  write

  `b_wr_addr`             Input                   Weight write address

  `b_wr_data`             Input                   Weight data

  `b_rd_en`               Input                   Enable weight-buffer
                                                  read

  `b_rd_addr`             Input                   Weight read address

  `b_rd_data`             Output                  Read weight data

  `c_wr_en`               Input                   Enable C/partial-sum
                                                  write

  `c_wr_addr`             Input                   C-buffer write address

  `c_wr_data`             Input                   INT32 partial-sum or
                                                  result data

  `c_rd_en`               Input                   Enable C-buffer read

  `c_rd_addr`             Input                   C-buffer read address

  `c_rd_data`             Output                  Read partial sum or
                                                  result

  `buffer_select`         Input/control           Selects the active
                                                  ping-pong buffer

  `buffer_available`      Output/status           Indicates availability
                                                  according to the
                                                  defined ownership
                                                  protocol
  -----------------------------------------------------------------------

This is a preliminary logical interface. It remains to be decided
whether A and B share a common address/data interface or have
independent interfaces, and whether each memory uses a single-port,
simple-dual-port, or true-dual-port organization.

## 1.6 Read and Write Behavior

The specification shall define:

1.  Whether reads are synchronous.
2.  The number of clock cycles from read request to valid read data.
3.  Whether writes occur on the active clock edge.
4.  Whether a read and write to the same address in one cycle are
    permitted.
5.  What data is returned for a same-address read/write collision.
6.  Whether buffers require explicit clearing or may begin with
    unspecified contents.
7.  How the controller knows that the selected buffer contains valid
    data.

For initial planning, synchronous storage with clearly specified read
latency is preferred. The design shall not rely on undefined
read-during-write behavior.

Resetting a memory's control signals does not automatically clear every
memory location. If initialization is required, an explicit
initialization mechanism or a valid-data tracking scheme must be
specified.

## 1.7 Ping-Pong Buffer Behavior

**Buffer A --- Read / Compute**

Supplies the current tile to the compute datapath.

**Buffer B --- Fill / Prepare**

Receives the next tile, provided the transfer and storage interfaces
allow it.

After the current tile is no longer needed and the next tile is ready,
the controller may switch buffer ownership.

The specification must prevent a buffer switch before the next tile is
valid and prevent writes into a buffer that is still being consumed.

The same principle applies to the A and B ping-pong buffers. They may
switch independently if the dataflow and controller explicitly support
that behavior.

## 1.8 Reset and Initialization Requirements

-   Reset storage control registers and buffer-ownership state.
-   Reset write enables and other control signals to their inactive
    values.
-   Define whether stored data is retained or considered invalid after
    reset.
-   Ensure that the controller cannot consume a tile before its contents
    are valid.
-   Define the initialization mechanism for C/partial-sum values before
    accumulation.

The initial design recommendation is to use valid-data tracking and
explicit partial-sum initialization rather than depending on every BRAM
location being reset.

## 1.9 Corner Cases

-   Read from an invalid or uninitialized location.
-   Simultaneous read and write to the same address.
-   Buffer switch while the current tile is still in use.
-   Input arriving while both ping-pong buffers are occupied.
-   Reset during a write.
-   Incomplete tile writes.
-   C-buffer read-modify-write sequences.
-   Partial-sum retention across multiple K tiles.
-   Buffer exhaustion or attempted overwrite.
-   Memory-depth overflow due to an invalid address.
