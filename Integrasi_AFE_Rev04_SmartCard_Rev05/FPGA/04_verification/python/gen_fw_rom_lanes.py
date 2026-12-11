#!/usr/bin/env python3
"""Split 8051 byte-per-line fw_picc_full.mem into 4 interleaved 2048-byte BRAM lanes
for zero-wait-state 32-bit unaligned instruction fetch in OpenCores OC8051."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC_MEM = ROOT / "03_firmware" / "rom" / "fw_picc_full.mem"
OUT_DIR = ROOT / "05_fpga" / "mem"
ROM_BYTES = 8192  # 8 KB CODE ROM (4 x 2048 bytes)
LANE_DEPTH = ROM_BYTES // 4

def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    raw_bytes = []
    for line in SRC_MEM.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith("//"):
            continue
        raw_bytes.append(int(s, 16) & 0xFF)

    if len(raw_bytes) > ROM_BYTES:
        raise ValueError(f"Firmware image ({len(raw_bytes)} B) exceeds {ROM_BYTES} B ROM")

    # Verify reset vector sanity (LJMP = 0x02 at 0x0000)
    if raw_bytes[0] != 0x02:
        raise ValueError(f"Expected LJMP (0x02) at 0x0000, got 0x{raw_bytes[0]:02X}")

    padded = raw_bytes + [0x00] * (ROM_BYTES - len(raw_bytes))

    for lane in range(4):
        lane_path = OUT_DIR / f"fw_picc_lane{lane}.mem"
        lane_vals = [f"{padded[4 * i + lane]:02X}" for i in range(LANE_DEPTH)]
        lane_path.write_text("\n".join(lane_vals) + "\n", encoding="utf-8")
        print(f"Wrote {lane_path} ({len(lane_vals)} bytes)")

    print(
        f"Firmware ROM split OK: {len(raw_bytes)} active bytes padded to {ROM_BYTES} B "
        f"(first 6 bytes: {' '.join(f'{b:02X}' for b in raw_bytes[:6])})"
    )

if __name__ == "__main__":
    main()
