"""Write independent trigonometric reference vectors for cordic_pipeline_tb."""

import math
from pathlib import Path


Q14 = 1 << 14
CODE_DIR = Path(__file__).resolve().parents[1] / "code"
OUTPUT = Path(__file__).resolve().with_name("cordic_vectors.dat")
VECTOR_COUNT = 24


def expected_q14(word):
    angle = word & 0xFFFF
    if angle >= 0x8000:
        angle -= 0x10000
    radians = angle * math.pi / Q14
    trig = math.cos if word & 0x10000 else math.sin
    raw = trig(radians) * Q14
    magnitude = math.floor(abs(raw) + 0.5)
    return -magnitude if raw < 0 else magnitude


def main():
    words = [int(line, 16) for line in (CODE_DIR / "memfile.dat").read_text().split()]
    if len(words) != VECTOR_COUNT:
        raise ValueError(f"Expected {VECTOR_COUNT} input words, got {len(words)}")
    vectors = [(word, 16, 32) for word in words]
    with OUTPUT.open("w", encoding="ascii") as output:
        for word, iterations, tolerance in vectors:
            output.write(f"{word:05x} {iterations:d} {expected_q14(word):d} {tolerance:d}\n")
    print(f"{len(vectors)} reference vectors written to {OUTPUT.name}")


if __name__ == "__main__":
    main()
