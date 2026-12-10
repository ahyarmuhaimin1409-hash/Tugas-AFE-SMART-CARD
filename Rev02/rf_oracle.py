"""Kontrak independen dari pembentuk netlist. Satuan waktu mikrodetik."""
import numpy as np
ETU = 128 / 13.56
# Slot setengah ETU dihitung manual untuk 1001, riwayat 0.
GOLD = 4 + np.array([1, 4, 7]) * ETU / 2

def inspect_edges(t, pin):
    change = np.flatnonzero(pin[1:] != pin[:-1]) + 1
    change = change[t[change] >= 3.5]
    expected = sorted([(x, False) for x in GOLD] + [(x+2.3, True) for x in GOLD])
    for i, (start, level) in enumerate(expected):
        if i >= len(change):
            return 'missing', start
        j = change[i]
        if pin[j] != level or not start-.05 <= t[j] <= start+1.8:
            return 'edge/time', t[j]
    if len(change) > len(expected):
        return 'extra', t[change[len(expected)]]
    return 'PASS', None

def decode_capture(t, pin, previous, count):
    # Format latihan memakai satu jeda penanda sebelum slot data pertama.
    edge = np.flatnonzero(pin[:-1] & ~pin[1:]) + 1
    if not len(edge):
        return '', 'marker absent'
    anchor = t[edge[0]]
    bits = ''
    for i in range(count):
        start = anchor + (1+i)*ETU
        idx = np.searchsorted(t,[start+.55,start+ETU/2+.55])
        if max(idx) >= len(t):
            return bits,'truncated'
        first, middle = ~pin[idx]
        if middle and not first:
            bit = 1
        elif not middle and first == (previous == 0):
            bit = 0
        else:
            return bits,'illegal symbol'
        bits += str(bit)
        previous = bit
    return bits,'valid'
