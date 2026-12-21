"""Plant one bug at a time in a copy of the FIFO and check that the test catches it.

Run:  python3 bug_hunt.py
"""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ORIGINAL = (ROOT / "rtl" / "fifo.sv").read_text()

# (name, correct code, buggy code)
BUGS = [
    ("Write accepted when full",
     "assign write_accepted = write_enable && !full;",
     "assign write_accepted = write_enable;"),
    ("Read accepted when empty",
     "assign read_accepted  = read_enable  && !empty;",
     "assign read_accepted  = read_enable;"),
    ("full ignores the lap bit",
     "assign full  = (write_lap != read_lap) && (write_cell == read_cell);",
     "assign full  = (write_cell == read_cell);"),
    ("empty ignores the lap bit",
     "assign empty = (write_pointer == read_pointer);",
     "assign empty = (write_cell == read_cell);"),
    ("Reset forgets the read pointer",
     "            read_pointer  <= '0;\n",
     ""),
    ("Reads the next cell (off by one)",
     "read_data <= memory[read_cell];",
     "read_data <= memory[read_cell + 1'b1];"),
    ("Read pointer stuck during read+write",
     "if (read_accepted)  read_pointer  <= read_pointer  + 1'b1;",
     "if (read_accepted && !write_accepted) read_pointer <= read_pointer + 1'b1;"),
    ("read_data changes on a refused read",
     "if (read_accepted)  read_data <=",
     "if (read_enable)    read_data <="),
]

caught = 0
with tempfile.TemporaryDirectory() as tmp:
    for i, (name, good, bad) in enumerate(BUGS, 1):
        assert ORIGINAL.count(good) == 1, f"cannot find the code for: {name}"
        buggy = Path(tmp) / f"fifo_bug{i}.sv"
        buggy.write_text(ORIGINAL.replace(good, bad))
        result = subprocess.run(
            ["bash", str(ROOT / "run_tests.sh")],
            env={**os.environ, "FIFO_RTL": str(buggy)},
            capture_output=True, text=True,
        )
        found = result.returncode != 0
        caught += found
        print(f"{i}. {name:40s} {'CAUGHT' if found else 'ESCAPED'}", flush=True)

print(f"\nCaught {caught} of {len(BUGS)} bugs")
