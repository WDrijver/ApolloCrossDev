# Tests for -msaved-regs=

- `movem_gen.py` writes `movem_probe.s` and `movem_probe.c`: every address mode of
  `datastm`, `dataldm`, `fstorem.d` and `floadm.d` with 1 to 24 registers. Build both
  into one program; on a V4 it must end with `0 of ... wrong`.
- `bash mk.sh 120` writes 120 random programs (`q/q*.c`; the even ones have an asm with FP operands) and `main.c`. Link them with
  `eh.cpp` (exceptions and setjmp), `asm.c` (asm with FP operands) and `abi.s`, and `main.c` with `-DPD=` the first
  persistent register (32 without a list). The output must equal `expected.txt`,
  without the word CHANGED.
