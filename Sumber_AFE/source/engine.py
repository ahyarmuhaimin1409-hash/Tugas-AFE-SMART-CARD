"""Run a plain SPICE deck with the ngspice shared library (Linux)."""
import ctypes as ct
from ctypes.util import find_library
from pathlib import Path
import sys
MESSAGES = []
CALLBACK = ct.CFUNCTYPE(ct.c_int, ct.c_char_p, ct.c_int, ct.c_void_p)
@CALLBACK
def message(line, ident, user):
    MESSAGES.append(line.decode(errors="replace"))
    return 0

def run(deck):
    spice = ct.CDLL(find_library("ngspice") or "libngspice.so.0")
    spice.ngSpice_Init(message, None, None, None, None, None, None)
    for cmd in ("set nomoremode", "version", "source " + str(deck), "destroy all", "remcirc"):
        spice.ngSpice_Command(cmd.encode())
    return MESSAGES[:]

if __name__ == "__main__":
    print("\n".join(run(Path(sys.argv[1]).resolve())))
