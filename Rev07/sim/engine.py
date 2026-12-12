"""Isolated libngspice runner for the local console test deck only."""
from ctypes import CDLL,CFUNCTYPE,c_int,c_char_p,c_void_p
from ctypes.util import find_library
import sys
lib=CDLL(find_library('ngspice') or 'libngspice.so.0')
@CFUNCTYPE(c_int,c_char_p,c_int,c_void_p)
def show(s,k,data):
    print(s.decode(errors='replace'),flush=True)
    return 0
@CFUNCTYPE(c_int,c_int,c_int,c_int,c_int,c_void_p)
def bye(status,immediate,quit_cmd,k,data):
    print('Exit code',status)
    return 0
if lib.ngSpice_Init(show,None,bye,None,None,None,None):raise RuntimeError('ngSpice_Init')
lib.ngSpice_Command(b'version')
if lib.ngSpice_Command(b'source afe07.cir'):sys.exit(1)
