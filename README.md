# Synchronous FIFO - design and verification

A synchronous FIFO written in SystemVerilog (16 entries, 8 bits each), with a random testbench that checks it every clock cycle.

![Block diagram](docs/fifo_diagram.png)

## Files

- `rtl/fifo.sv` - the FIFO
- `tb/tb_fifo.sv` - the testbench
- `run_tests.sh` - runs the testbench with depth 2, 4 and 16
- `bug_hunt.py` - puts bugs in the FIFO one at a time and checks that the testbench finds them

## Design

- `WIDTH` and `DEPTH` are parameters. `DEPTH` has to be a power of 2.
- The read and write pointers have one extra bit that flips every time a pointer wraps around. Same cell and same extra bit means empty. Same cell and different extra bit means full.
- A write when the FIFO is full is ignored. A read when it is empty is ignored.
- `read_data` is a register, so the data comes out one clock after the read.
- Reset is synchronous. It clears the pointers but not the memory.

## Testbench

- The expected contents are kept in a SystemVerilog queue. The queue decides by itself when the FIFO is full or empty, it doesn't use the FIFO's flags.
- Every cycle it checks `empty`, `full` and `read_data`. `read_data` also has to stay the same when there was no read.
- 20,000 random cycles for each depth. The chance of a write or read changes over time so the FIFO gets filled up and emptied many times. There are also random resets.
- At the end it counts how many times each case happened (empty / middle / full, with every combination of read and write, and reset at each level). If a case never happened the test fails.

## Bug hunt

| # | Bug | Found? |
|---|---|---|
| 1 | Write accepted when full | Yes |
| 2 | Read accepted when empty | Yes |
| 3 | `full` ignores the extra bit | Yes |
| 4 | `empty` ignores the extra bit | Yes |
| 5 | Reset doesn't clear the read pointer | Yes |
| 6 | Reads from the wrong cell | Yes |
| 7 | Read pointer doesn't move when reading and writing together | Yes |
| 8 | `read_data` changes on a read that was refused | Yes, after a fix |

The first version of the testbench only checked `read_data` after a real read, so bug 8 was not found (7 out of 8).
After I added a check that `read_data` stays the same, the test also failed on the original FIFO: a read during reset still changed `read_data`.
I fixed the FIFO so nothing is read or written during reset. Now the FIFO passes and all 8 bugs are found.

## How to run

Needs Verilator 5 and Python 3.

```bash
bash run_tests.sh
python3 bug_hunt.py
```

## Ideas for later

- FIFO with two different clocks
- SystemVerilog assertions
- UVM testbench
