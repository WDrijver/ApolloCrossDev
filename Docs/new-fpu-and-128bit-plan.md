# From the old FPU to the new FPU, and better 68080 / 128-bit AMMX code

A plan for GCC 6.50 Dev, written 2026-12-26. It belongs to `-mnew-fpu`
(`Compilers/_archives/patches/m68k-new-fpu.patch` and
`binutils-68080-new-fpu.patch`, branch `claude/new-fpu`). The normal
GCC-6.50-Dev is not changed by any of this.

- **Old FPU**: the 68881 instructions, opcodes `$F2xx`/`$F3xx`, FP0-FP7.
- **New FPU**: the three-operand instructions, opcodes `$FCxx`/`$FDxx`,
  FP0-FP31 (decoder sheet 5 of 2026-12-25, NEWFPU tab).
- **Measured** means on a V4 with core 12952 (it reports 12953). **Counted**
  means in the code of 287 C files (msun, Lua, zlib, jpeg, timidity).
  **Estimate** means neither: measure before relying on it.

## Summary

1. With `-mnew-fpu`, the compiler itself emits almost only new FPU code:
   11,978 new instructions against about 950 old ones (counted, `-O2`).
   What is left is conditional branches and sets (`fbcc`/`fscc`), and
   `long double` in memory (`fmove.x`).
2. **Most of the old FPU code in a finished program comes from the prebuilt
   libraries**, not from the compiler: libm alone has 11,561 old
   instructions. They are also the part that gives wrong digits: on this core
   `fmovem.x` and `fmove.x` to memory lose the low 5 bits of a double, and the
   libraries save FP2-FP7 that way.
3. So the order is: libraries first, `long double` second, and `fbcc` last,
   because the core has no new instruction for it yet.
4. For integer and AMMX code, the best value for little work is: accept PR
   #45 (no memory-indirect operands), `moviw.l`, `clr16`/`move16` in
   `memset`/`memcpy`/struct copies, and a corrected pipeline model.
   Intrinsics for 128-bit AMMX come before auto-vectorisation.

## A. What still uses the old FPU

### A1. In the code the compiler generates

Counted at `-O2 -m68080 -m68881 -mnew-fpu`.

| What | Count | Where in GCC | Why | New-FPU replacement | Effort |
|---|---|---|---|---|---|
| `fbcc` (branch on an FPU compare) | 352 | `m68k.md`: the `beq` ... `bunge` patterns, `OUTPUT_JUMP` and `fj..` | NEWFPU has FCMP and FTST but no branch. `fcmpn` and `ftstn` set the FPSR, and `fbcc` reads it | None in sheet 5: a question for the core developer. For sign tests under `-ffast-math`: see A3 | Small once an instruction exists |
| `fscc` (set on an FPU compare) | 46 | `m68k.md`: `cstore<mode>4` and the `s..` patterns | As above | As above | Small |
| `fmove.x` with memory | 546 | `m68k.md`: `movxf`; `m68k_newfpu_mem_p` refuses XFmode | `long double` is a 12-byte XFmode value. NEWFPU has only long, single and double in memory | Make `long double` 64 bits: see A2 | Medium: an ABI change |
| 68881 code in `asm` statements | a few | The user's source, `math-68881.h` | The compiler doesn't look inside `asm` | Rewrite `math-68881.h` for `__M68K_NEW_FPU__` | Small |

Already converted, with nothing of the old form left in the count:

| What | Now | Where |
|---|---|---|
| Add, subtract, multiply, divide, square root, negate, absolute value | `fadd`, `fsub`, `fmul`, `fdiv`, `fsqrtn`, `fnegn`, `fabsn` with three operands | `newfpu.md` |
| Compare and test | `fcmpn`, `ftstn` (only the branch behind them is old) | `newfpu.md`: `*newfpu_cmp`, `*newfpu_tst` |
| C cast to integer (`fintrz`) | `fintrzn` + `fstore.l`. The "round to zero" store of the sheet rounds to nearest on this core, so the `fintrzn` has to stay | `*newfpu_fix<mode>si` |
| Constants (`fmovecr`) | `fload.s #` or `fload.d #`; `standard_68881_constant_p` returns 0 | `m68k.c` |
| Saving FP2-FP7 in prologue and epilogue (`fmovem.x`) | `fstorem.d` / `floadm.d`: exact, and 8 instead of 12 bytes a register | `m68k_newfpu_save_regs` |
| `sin`, `cos`, `log`, `exp` ... under `-ffast-math` | Library calls. NEWFPU has none of them, and the old ones are inexact on this core: `flognp1` returns ln(x), and `ftan` of a NaN stops the core | `TARGET_OLD_68881` in `m68k.md` |

### A2. `long double`

An FP register of this core holds a double. `fmove.x` to memory writes 8 of
the 12 bytes and loses the low 5 bits (measured), so `long double` is now
*less* exact than `double` once it passes through memory.

Proposal: `-mlong-double-64`, on by default with `-mnew-fpu`. Set
`LONG_DOUBLE_TYPE_SIZE` to 64 in `m68k.h`, and define `__LONG_DOUBLE_64__`
for the headers. This removes all `fmove.x`, and the XFmode helpers of libgcc
are no longer called. It is an ABI change for `long double` only: arguments,
struct layout and `printf("%Lf")`. Libraries must be built the same way, so it
belongs in the new multilib of A4. In new code, use `double`.

### A3. Conditional branches

Compare plus `fbcc` costs about 21 cycles in our test, against about 7 for an
operation plus a store (measured; the compare test also held a `nop`, which is
a pipeline barrier, so 21 is too high). Much of it is waiting for the 6-cycle
FCMP.

Options, best first:

1. Ask the core developer for a new-FPU compare that sets the integer CCR.
   Then a normal `bcc.s` follows, which predicts, and which the core runs as a
   conditional instruction when it skips just one (knowledge base:
   *predicated bcc over one instruction*).
2. Until then, only under `-ffast-math`, and only for `<` and `>=`: subtract
   and test the sign bit in a data register.

   ```asm
   ; branch if fp0 < fp1
   fsub     fp1,fp0,fp2       ; fp2 = fp0 - fp1
   fstore.s fp2,d0            ; the sign is bit 31
   tst.l    d0
   bmi.s    less
   ```

   Not proven. Test first: NaN, infinities, and very small differences
   (`fstore.s` must keep the sign when the value becomes 0). It is four
   instructions instead of two, so keep it only if it is really faster.
3. Schedule better: put 5 or more cycles of other work between `fcmpn` and
   the `fbcc`. The model has the FCMP latency; `fbcc` patterns are not tied to
   it. Look at this when the pipeline model is corrected (C2).

### A4. In the prebuilt libraries

`-m68080 -m68881` links the `libm020/libm881` libraries (checked in a link
map). `-print-multi-directory` prints `.`, which is misleading. Old FPU
instructions in the installed libraries (counted; data that looks like code
can add a few):

| Library | Objects with old FPU | Instructions | Largest users |
|---|---|---|---|
| newlib `libm.a` | 246 of 346 | 11,561 | Bessel functions, `pow`, `lgamma` |
| libnix `libm.a` | 164 of 222 | 3,018 | `erf`, `expm1`, `log1p`, `cbrt`, `printf` size count |
| clib2 `libm.a` | 87 of 93 | 2,409 | `erf`, `expm1`, `tan` |
| SDL_mixer | 11 of 21 | 2,032 | `effect_position` |
| libgcc | 35 of 94 | 1,409 | complex multiply and divide (`_muldc3`, `_divdc3`, `_mulxc3` ...), `xfpgnulib` |
| newlib `libc.a` | 42 of 431 | 374 | `dtoa`, `ecvtbuf`, `ldexp`, `modf` |
| SDL | 3 of 60 | 251 | audio conversion, gamma, YUV |

libstdc++ was not counted: the disassembler reads it as one object. The other
prebuilt libraries (freetype, vorbis, ffmpeg, timidity) were not counted.

| Part | Source | What to do | Effort |
|---|---|---|---|
| New multilib | `gcc/config/m68k/t-amigaos`: `MULTILIB_OPTIONS`, `MULTILIB_DIRNAMES`; the `-fl` rules in `m68kamigaos.h` (line 520) | Add a directory for `-m68080 -m68881 -mnew-fpu`. This also gives the libraries 68080 integer code for the first time: they are 68020 code now | Medium |
| libgcc | `libgcc/libgcc2.c` (complex), `libgcc/config/m68k/fpgnulib.c` through `t-floatlib` | Rebuild. The C code needs no change. `fpgnulib.c` is soft-float: with an FPU only the integer/float helpers and the XFmode ones are used, and A2 makes the last ones unnecessary | Small |
| newlib and libnix maths, libc `dtoa` | `newlib/libm/{math,common,complex}`, libnix `math` | Rebuild, then replace the functions that depend on correct rounding: see below | Large |
| `sin`, `exp`, `log`, `pow` in libnix | They call mathieeedoubtrans.library | Nothing in the compiler: ApolloOS on the redesign branch already has these libraries on the new FPU | None |
| SDL, SDL_mixer and other extras | The install scripts, part 6 | Rebuild with the option | Small |

**Rebuilding alone is not enough for the maths.** `fadd` and `fsub` truncate,
`fdiv` has about 40 correct bits and `fsqrt` about 29 to 32 (measured). msun
code assumes correct rounding, for example when it adds and subtracts
`0x1.8p52` to round. The rewritten functions in ApolloOS show what is needed:
an exact residual step after a division or square root, and `fintrzn` instead
of the rounding trick. The compiler should offer the same: a `-mnew-fpu-precise`
option that adds one correction step to `/` and `sqrt()`, off under
`-ffast-math` (medium effort).

## B. The conversion plan

Each step is its own change, off by default, and ends with a test on a V4.

| Step | What | Test that must pass | Effort |
|---|---|---|---|
| 1 | Run the install script from start to finish with the two patches, on macOS and Linux | Without the option, the code of the 287 files is identical to today (`sweep.sh default`: passed for the manual build) | Small |
| 2 | Multilib for `-mnew-fpu`: libgcc, libnix, newlib libc | No `$F2xx`/`$F3xx` in the new directory except `fbcc`/`fscc`. The compiler test program gives the same bits as before | Medium |
| 3 | `-mlong-double-64` with it | No `fmove.x` in the 287 files; `printf`, `scanf` and struct tests | Medium |
| 4 | Maths library: rebuild, then correct the functions that need rounding | Every function against a host reference with exact arithmetic: 100,000 random values plus the special cases. Report the largest error in units in the last place, old against new | Large |
| 5 | `-mnew-fpu-precise` for `/` and `sqrt()` | As step 4, and the cycle cost | Medium |
| 6 | FP8-FP13 by default (`-mnew-fpu-regs=14`) | A stress run with several FPU programs at once. Only on an OS that saves FP8-FP31 at a task switch (ApolloOS from the redesign branch) | Small |
| 7 | FP14-FP31 | `bbb-opts.c` keeps registers in 32-bit masks; widen them to 64 bits first (C6) | Large |
| 8 | `fbcc`/`fscc`, once the core has an instruction for it | Compare matrix: smaller, equal, larger, NaN, infinities, signed zero | Small |
| 9 | Rebuild SDL, SDL_mixer and the other libraries | Listening test and a timing before and after | Small |

**How to test on a V4**

1. Host first: `test/run/check.py` runs the program in an interpreter and
   compares every bit with the host.
2. On the V4: `rundev.py` compares old code, new code and the host, at `-O0`,
   `-O2`, `-Os`, `-O3` and with 14 registers. A small difference is normal
   where the core truncates; list each one.
3. Speed: `bench.py`, warm passes only, at four code alignments. Report the
   first pass apart, because the core pairs from the second pass on.
4. Two programs at the same time, to catch registers that a task switch
   doesn't save.
5. Keep a table per core number. A new core can change precision, `fcmp` of
   two infinities (now unordered) or the `fstore` rounding.

What to expect: the instructions themselves are equally fast (measured: 6
cycles latency, one a cycle). The gain comes from fewer copies and more
registers. The Mandelbrot loop went from 2,715 to 2,535 cycles, 7 % faster.
**The better reason to convert is exact register saves.**

## C. Other improvements for the 68080 and 128-bit AMMX

Ranked by gain for the effort. "Guideline" is the core developer's coding
guidelines in the knowledge base (`core/cpu-68080/coding-guidelines.md`).

| # | Change | Gain | Effort | Basis |
|---|---|---|---|---|
| C1 | No memory-indirect operands (PR #45) | High: 7.3 % on Lua (measured, in the PR). Counted: 1,847 such operands in 177,050 instructions | Done, needs review | Guideline, rules 2 and 6: "DO NOT USE IT" |
| C2 | Correct the pipeline model and the costs | Medium, on all code (estimate) | Small to medium | PRM timing page, second-pipe list |
| C3 | `clr16` and `move16` for `memset`, `memcpy`, struct copies | High for memory work: `memset` 1 KB 277 to 83 cycles, copy 1 KB 207 to 148 (measured, hand-written ApolloOS code) | Medium | Guideline, AI rules 4 and 6 |
| C4 | `moviw.l` | Small but everywhere: 1,918 places, 2 bytes each (counted) | Small | Guideline, rule 2 and AI rule 2 |
| C5 | Intrinsics for 128-bit AMMX | High for pixels and sound: up to 10 times on ApolloOS PNG filters, 3 times on the JPEG transform (measured, assembler) | Medium | Guideline, AI rule 7 |
| C6 | 32 data registers (D8-D31) | High in large loops, none in small ones (estimate) | Large | PRM, BANK prefix |
| C7 | More accumulators when unrolling FPU sums | Up to 2 times on dot products (estimate) | Small | Guideline, rule 8 (FPU) |
| C8 | Conditional code over one instruction | Small (estimate) | Small | PRM, optimizing |
| C9 | Auto-vectorisation | Medium, few loops qualify (estimate) | Large | Decoder sheet, AMMX tab |
| C10 | `move2` | Small: `movem` is as good for most saves | Medium | Measured: 11 registers 24 to 15 cycles when cached, but 41 to 90 on the first run |

Already right: counted loops use `dbra.l` with the counter in a data register,
and `addiw.l` and `cmpiw.l` are generated.

### C2. Pipeline model (`config/m68k/m68080.md`, `m68k.c`)

- `fsqrt` and `fneg` are in no reservation, so the scheduler thinks a square
  root is ready at once. The PRM gives 22 cycles. Add both: `fneg` 1,
  `fsqrt` 22.
- `fdiv` is 9 and `fmul` 6; the PRM gives 10 and 5. Our measurement gives
  about 5 for `fmul` and 6 for `fadd`.
- The issue rate is 2. The PRM shows close to 3 simple instructions a cycle
  on a core with three pipes, and an earlier measurement on core 12900 saw 2.
  Measure on the current core, then set it.
- Bitfields, `mul`, `div`, `movem` and `addx`/`subx`/`negx` go in the first
  pipe only. The model lets `alux_l` and `bfext` use both.
- Fused pairs are not modelled. Keep `move.l d0,d1` + `add.l d2,d1`,
  `move.l (a0)+,(a1)+` twice, and `move.w (a0),d0` + `ext.l d0` next to each
  other with `TARGET_SCHED_MACRO_FUSION_PAIR_P`, which GCC 6 has.
- GCC writes `clr.l d0` + `move.b (a0),d0` to load an unsigned byte (281
  places counted). The PRM's fused pair starts with `moveq #0,d0`. Measure
  both; if only `moveq` fuses, it is a one-line change for the same size.
  Then `movz.b` brings nothing: it is as long as the pair.

### C3. Memory instructions

Today a 64-byte struct copy is 16 times `move.l (a1)+,(a0)+`, and clearing it
is 16 times `clr.l (a0)+`. The loop in guideline form, for a length that is a
multiple of 16 with the count in D0:

```asm
; copy: a0 = source, a1 = destination, d0 = length / 16
    bra.s   2f
1:  .short  0x0ed8,0x5419     ; move16 (a0)+,(a1)+
2:  dbral   d0,1b

; clear: a0 = destination, d0 = length / 16
    bra.s   2f
1:  .short  0x0e58,0x081e     ; clr16 (a0)+
2:  dbral   d0,1b
```

Where: `m68k_emit_movmemsi` and `m68k_emit_setmemsi` (called from `movmemsi`
and `setmemsi` in `m68k.md`), and `memcpy`/`memset` in the libraries.

- Use only `(An)`, `(An)+` and `-(An)` as destination. `move16` with a
  `d16(An)` destination loses data on this core, and the core developer lists
  it as not supported.
- No alignment code: the 68080 needs none (guideline, rule 7).
- One stream per loop, one instruction in it, no unrolling (guideline, rule 4
  and the addition of 2026-12-13).
- `clr16` leaves the CCR unchanged; `clr.l` doesn't. The pattern must not say
  that it sets the flags.
- Not for hardware registers: accesses to `volatile` data must stay as they
  are.
- These instructions exist only on Core 12900 and newer, so they need an
  option of their own (for example `-mmove16`).
- **Trap:** the assembler accepts `move16 (a0)+,(a1)+` today, but writes the
  68040 opcode `$F620`. Add the new forms to `m68k-opc.c` under other names.

### C4. `moviw.l`

`move.l #1000,d0` is 6 bytes; `moviw.l #1000,d0` (`$303D $03E8`) is 4. It
takes every value from -32768 to 32767, also to memory. Decoder sheet: in the
core, second pipe allowed.

- 740 places with a 16-bit value, and 1,178 with a small value to memory,
  where `moveq` can't be used (counted).
- Add it to the assembler, then to the long-move output in `m68k.c`
  (`output_move_simode` and its constant helper) for `TARGET_68080`.
- Where it helps, load first and add the constant after:
  `move.l (4,sp),d0` + `addiw.l #1000,d0`. GCC now loads the constant first
  and adds the memory operand. Both are two instructions.

### C5 and C9. 128-bit AMMX in C

**Intrinsics first.** GCC knows nothing about V0-V31 now.

1. A header with inline functions around `asm`, with fixed V registers. No
   compiler change, usable at once, but the programmer picks the registers.
2. V0-V31 as a real register class with a constraint and a 16-byte type
   (`typedef unsigned char v16qi __attribute__((vector_size(16)))`), and
   builtins for the instructions. The compiler then allocates and schedules.
   This needs hard register numbers above 31, so C6's mask change comes first.

Rules for both, from the knowledge base's decoder reading rules:

- 128-bit is word 2 bit 6 = 1, although the sheet shows 0.
- The fifth register bit goes by position: bits 15-12 of word 2 use word 1
  bit 7, bits 11-8 use bit 6.
- Never the 64-bit forms: the redesign cores don't have them.
- All V registers are scratch over a call.
- No builtin for `PCMP`, `PMIN`, `PMAX`, `PABS` and `VPERM` yet: in 128 bit
  they give no useful result on core 12952. `PADDss.W`/`PSUBss.W` saturate
  unsigned there, unlike the sheet.

**Auto-vectorisation later.** The sheet has only byte and word lanes for add
and subtract, so loops over `int` can't use it, and without working compares
and minimum/maximum GCC can't vectorise loops with a condition or a clamp.
What remains is byte and word add, subtract, average and logic. Wait until the
compares work, then add the `V16QI` and `V8HI` patterns.

### C6. 32 data registers

A test loop with ten live values and temporaries put 4 variables on the stack
and moved others through address registers. With D8-D31 it would need neither.

- `bbb-opts.c` (6,439 lines) keeps register sets in 32-bit masks, and hard
  registers 0-30 are taken. Change the masks to 64 bits first, with identical
  output as the test.
- Each use of D8-D31 costs a BANK prefix of 2 bytes. An instruction in the
  second pipe may be 8 bytes, prefix included. So these registers should be
  used last, and only instead of a stack slot.
- For a single register operand both bank fields must be set (AA = BB), also
  for `#imm,Dn`. The assembler must do this. Now it silently reads
  `move.l d0,e1` as a store to a symbol called `e1`.
- `movem` doesn't reach them: make them scratch over calls.
- Only on an OS that saves them at a task switch.

### C7. FPU sums

`fadd` has 6 cycles latency, so a sum in one register takes at least 6 cycles
an element. `-O3 -ffast-math -funroll-loops -fvariable-expansion-in-unroller`
makes two sums. For the 68080, set
`--param max-variable-expansions-in-unroller=6` by default with
`-mnew-fpu-regs=14`. A dot product is three FPU instructions an element, so 3
cycles is the limit: at best twice as fast as one sum. Only for FPU loops:
integer loops should not be unrolled (guideline, rule 4).

### C8. Conditional instructions

GCC writes `abs()` as a branch to a `neg.l` placed after the `rts`. Better:
`bpl.s` over one `neg.l`, which the core runs as one conditional instruction.
Raise the threshold for if-conversion to exactly one instruction, and stop
block reordering from moving such a block away.

## D. Proposed order

1. Review PR #45 (C1).
2. Step 1 of the conversion plan: the full install run.
3. C4, C2 and the assembler names for C3 and C4: small, and useful for
   everyone on Core 12900 and newer.
4. Conversion steps 2 to 4: the libraries.
5. C3, then the C5 header.
6. 64-bit register masks in `bbb-opts.c`. They open FP14-FP31, D8-D31 and
   V0-V31.

## Questions for the core developer

1. Will the new FPU get a branch, or a compare that sets the integer flags?
   When will the old `fbcc` go away?
2. Is the precision of `fdiv`, `fsqrt` and the truncating `fadd`/`fsub` final?
   This decides how much of the maths library must be rewritten.
3. Will `fstore.s` round, and will "store, round to zero" do so? Then a C cast
   needs one instruction instead of two.
4. Does `clr.l dn` + `move.b (ea),dn` fuse, or only `moveq #0,dn`?
