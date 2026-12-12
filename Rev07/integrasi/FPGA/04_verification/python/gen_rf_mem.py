#!/usr/bin/env python3
"""Generate run-length encoded ISO/IEC 14443 Type-A Modified Miller stimulus (.mem)
for synthesizable $readmemh playback on Artix-7 FPGA (Scenario 1).

Format per 16-bit hex word:
  bit[15]    : afe_rx_in logic level (1 = RF carrier ON, 0 = 100% ASK pause)
  bits[14:0] : hold duration in 13.56 MHz (Fc) clock cycles (1..32767)
  0x0000     : end-of-sequence terminator
"""
from pathlib import Path

BIT_CYCLES = 128
PAUSE_CYC  = 34  # ~2.51 us ISO/IEC 14443-2 nominal pause


class RleStream:
    def __init__(self):
        self.segments = []  # list of [level, cycles]

    def add(self, level: int, cycles: int) -> None:
        if cycles <= 0:
            return
        if self.segments and self.segments[-1][0] == level and (self.segments[-1][1] + cycles) <= 32767:
            self.segments[-1][1] += cycles
        else:
            self.segments.append([level, cycles])

    def seq_z(self) -> None:
        self.add(0, PAUSE_CYC)
        self.add(1, BIT_CYCLES - PAUSE_CYC)

    def seq_x(self) -> None:
        self.add(1, 64)
        self.add(0, PAUSE_CYC)
        self.add(1, BIT_CYCLES - 64 - PAUSE_CYC)

    def seq_y(self) -> None:
        self.add(1, BIT_CYCLES)

    def send_short_frame(self, val7: int) -> None:
        prev = 0
        self.seq_z()  # SoF
        for i in range(7):
            b = (val7 >> i) & 1
            if b == 1:
                self.seq_x()
                prev = 1
            else:
                if prev == 1:
                    self.seq_y()
                else:
                    self.seq_z()
                prev = 0
        (self.seq_y if prev else self.seq_z)()  # encoded zero
        self.seq_y()  # EoF

    def send_std_frame(self, data_bytes: list[int]) -> None:
        prev = 0
        self.seq_z()  # SoF
        for byte_val in data_bytes:
            ones = bin(byte_val).count("1")
            odd_parity = 0 if (ones % 2 == 1) else 1
            for i in range(8):
                b = (byte_val >> i) & 1
                if b == 1:
                    self.seq_x()
                    prev = 1
                else:
                    if prev == 1:
                        self.seq_y()
                    else:
                        self.seq_z()
                    prev = 0
            # Send odd parity bit
            if odd_parity == 1:
                self.seq_x()
                prev = 1
            else:
                if prev == 1:
                    self.seq_y()
                else:
                    self.seq_z()
                prev = 0
        (self.seq_y if prev else self.seq_z)()  # encoded zero
        self.seq_y()  # EoF

    def to_words(self, pad_depth: int = 256) -> list[str]:
        words = []
        for level, cyc in self.segments:
            word = ((level & 1) << 15) | (cyc & 0x7FFF)
            words.append(f"{word:04X}")
        words.append("0000")  # Terminator
        while len(words) < pad_depth:
            words.append("0000")
        return words


def main() -> None:
    s = RleStream()
    # 1. Idle warm-up
    s.add(1, 200)
    # 2. REQA (0x26, 7-bit short frame) + gap for ATQA (04 00) reply
    s.send_short_frame(0x26)
    s.add(1, 4500)
    # 3. ANTICOLLISION (93 20) + gap for UID+BCC (04 A2 B3 C4 D1) reply
    s.send_std_frame([0x93, 0x20])
    s.add(1, 8500)
    # 4. SELECT (93 70 04 A2 B3 C4 D1 2F 60) + gap for SAK+CRC_A (08 B6 DD) reply
    s.send_std_frame([0x93, 0x70, 0x04, 0xA2, 0xB3, 0xC4, 0xD1, 0x2F, 0x60])
    s.add(1, 6000)

    assert len(s.segments) + 1 <= 256, f"Too many RLE segments: {len(s.segments)}"

    out_path = Path(__file__).resolve().parents[2] / "05_fpga" / "mem" / "rf_stimulus.mem"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    words = s.to_words(pad_depth=256)
    out_path.write_text("\n".join(words) + "\n", encoding="ascii")
    print(f"Generated {out_path} ({len(s.segments)} active RLE segments + terminator, padded to 256 words)")


if __name__ == "__main__":
    main()
