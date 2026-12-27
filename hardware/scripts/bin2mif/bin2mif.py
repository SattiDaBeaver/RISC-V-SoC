#!/usr/bin/env python3
import struct
import sys
from pathlib import Path

def bin_to_mif(bin_path: str, mif_path: str, depth: int = 4096, width: int = 32):
    raw = Path(bin_path).read_bytes()

    # Pad raw bytes to a 4-byte multiple
    if len(raw) % 4:
        raw += b"\x00" * (4 - (len(raw) % 4))

    words = list(struct.unpack(f"<{len(raw) // 4}I", raw))
    if len(words) > depth:
        raise ValueError(f"Binary has {len(words)} words, exceeds BRAM depth {depth}")

    lines = [
        f"DEPTH = {depth};",
        f"WIDTH = {width};",
        "ADDRESS_RADIX = HEX;",
        "DATA_RADIX = HEX;",
        "CONTENT",
        "BEGIN",
    ]

    for addr, word in enumerate(words):
        lines.append(f"{addr:04X} : {word:08X};")

    # Fill unused space with zeros (or swap 00000000 for 00000013 for RV32I NOPs)
    if len(words) < depth:
        lines.append(f"[{len(words):04X}..{depth - 1:04X}] : 00000000;")

    lines.append("END;")
    Path(mif_path).write_text("\n".join(lines) + "\n")
    print(f"Wrote {len(words)} words to {mif_path} (depth={depth})")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} <input.bin> <output.mif> [depth]")
        sys.exit(1)
    depth = int(sys.argv[3]) if len(sys.argv) > 3 else 4096
    bin_to_mif(sys.argv[1], sys.argv[2], depth)