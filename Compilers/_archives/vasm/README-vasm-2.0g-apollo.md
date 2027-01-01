# vasm 2.0g for Apollo 68080: base and patches

From Renaud Schweingruber (TuKo1982), 2026-11-08. This is the vasm I use in my
GCC-6.50-Dev toolchain. ApolloCrossDev `main` still builds 2.0f.

## Contents

| File | What it is |
|---|---|
| `vasm2_0g-daily-20260903.tar.gz` | Unmodified vasm 2.0g daily snapshot of 2026-09-03 (m68k backend 2.8d) |
| `patches/vasm2_0g-apollo-pcdest.patch` | Fix 1 |
| `patches/vasm2_0g-apollo-subflags-moveq.patch` | Fixes 2 and 3, apply after fix 1 |
| `scripts/GCC-6.50-Dev-scripts.patch` | Change to `GCC-6.50-Dev-Linux.sh` and `GCC-6.50-Dev-MacOS.sh`, against `main` at 3311406 |
| `check-vasm.sh` | Assembles small cases and compares the bytes |

The archive stays separate from the patches because the vasm licence allows redistribution
"without modifications". For the same reason there is no patched source tree or binary here.
The snapshot comes from the Wayback Machine copy of
`sun.hasenbraten.de/vasm/daily/vasm.tar.gz`, as the official server was unavailable.
SHA-1 `ffea7742f02430aa85f18a8439a2f32ab72b548c`, which matches the archive record.

## The fixes

All three only change `-m68080` output and are in `cpus/m68k/cpu.c`.

**1. `-m68080` made PC-relative destinations by default.**
`move.x <src>,label` became `move.x <src>,label(pc)`, also for addq/subq, bchg/bclr/bset, eor,
fmove and AMMX stores. The PRM68080 says a PC-relative destination is not calculated correctly
after some extended source formats. In my ApolloFloppy this printed garbage and corrupted memory.
The option meant for this is `OPT OA+`, off by default, but `APOLLO_PCDEST()` misses operand
types DN, MA, MI, BS and CT, so those fell through to the normal PC optimisation.
With the patch they need `OPT OA+`, which still works.

**2. `sub.l #w,<ea>` and `subi.l #w,<ea>` became `addiw.l #-w,<ea>`, which inverts C and X.**
Measured on a V4 (core 12847), 2000 - 1000 gives C=0 with `sub` and C=1 with `addiw.l #-1000`.
Any code that reads C or X after such a `sub` goes wrong. With the patch `sub` stays `sub`.
`add.l #w` still becomes `addiw.l`, as its flags are the same.

**3. `move.l #-128..127,Dn` did not become `moveq`.**
The Apollo `move` entry is a separate table entry, so the `OC_MOVE` test never matched it.
The patch enables the plain `moveq` form only: same flags, X kept. The other rewrites in that
branch stay off for Apollo, because `moveq` + `add.w` would change X.

| Source (`-m68080`) | Stock 2.0g | Patched |
|---|---|---|
| `move.b (table.l,d0.w),dest` | `15F0 ...` (PC) | `13F0 ...` (abs.l) |
| `addq.l #1,dest` | `52BA` (PC) | `52B9` (abs.l) |
| `sub.l #1000,d1` | `06C1 FC18` | `92BC 0000 03E8` |
| `subi.l #1000,d1` | `06C1 FC18` | `0481 0000 03E8` |
| `move.l #5,d0` | `203C 0000 0005` | `7005` |

**Side effect:** a `sub.l #w` is now 6 bytes instead of 4, and a label destination is abs.l
instead of (d16,PC), so existing `-m68080` asm projects can change size and branch offsets.
GCC output is not affected: GCC assembles with `m68k-amigaos-as`.

## Build by hand

```sh
tar -xzf vasm2_0g-daily-20260903.tar.gz
cd vasm
patch -p1 < ../patches/vasm2_0g-apollo-pcdest.patch
patch -p1 < ../patches/vasm2_0g-apollo-subflags-moveq.patch
make CPU=m68k SYNTAX=mot
cd ..
./check-vasm.sh vasm/vasmm68k_mot     # ends with ALL PASS, stock 2.0g fails 6 cases
```

## Put it in ApolloCrossDev

From the repository root, with the zip extracted to `$ZIP`:

```sh
cp $ZIP/vasm2_0g-daily-20260903.tar.gz $ZIP/patches/*.patch Compilers/_archives/vasm/
git apply $ZIP/scripts/GCC-6.50-Dev-scripts.patch
```

The scripts now start with `rm -rf vasm`, and this matters. `main` tracks
`Compilers/_archives/vasm/vasm/` with its Mach-O `.o` files and binaries. Those are newer than
the sources extracted from the 2.0g archive, so `make` keeps them. On Linux the link then stops
with `file format not recognized`. You may want to remove that tree from git as well.

Separately, `tar -xzf vasm.tar` fails on Linux with GNU tar, because `vasm.tar` is not gzipped.
The unchanged Linux script then builds the tracked tree instead. The script patch removes that
line.

## What was tested

- On Linux x86-64, on a fresh clone of `main` at 3311406: script patch applied, then the vasm
  section of `GCC-6.50-Dev-Linux.sh` run as it stands, and `check-vasm.sh` gives ALL PASS.
- The MacOS script has the same change but was not run: I have no Mac.
- `check-vasm.sh` on stock 2.0g: the 6 fix cases fail, the 5 control cases pass.
- Patched against stock on 10 real sources with `-m68020`: byte-identical.

Not reported to Frank Wille yet.

## Added in ApolloCrossDev: MOVE3Q (2026-12-29)

`vasm2_0g-apollo-move3q.patch`, applied after the two above, changes only `cpus/m68k/opcodes.h`:

- `move3q #x,<memory>` (also spelled `mov3q`) writes -1 or 1 to 7 as a long, in one word. It needs
  a 68080 core that has it: it is in the decoder sheet of core 13012, but core 13020 does not store
  anything yet (measured on a V4, 2026-12-29). vasm never turns a `move.l` into it by itself.
- `move.l` to and from `b0`-`b7` is an error now. Its opcodes became MOVE3Q and MOVE.B in core 13011.
- The LineA `mov3q` (cores 10280-10904) is gone.

## Added in ApolloCrossDev: TEX and REX (2026-12-31)

`vasm2_0g-apollo-tex-rex.patch`, applied after the three above:

- `tex (An,Ax,Ay*Dm),Dn` reads the byte at An + X + Y x Dm, `rex Dn,(An,Ax,Ay*Dm)` writes it. The
  words are those of the decoder sheet. Checked against it on a PC in all 65536 combinations of registers.
- **The third word depends on the core.** This form (`$4003` for the example `(a2,a3,a4*d0)`) is right on
  core 13083 and newer. It is wrong on core 13067, which needs `$C00B` there and otherwise takes Y from a
  data register. Core 13062 was only tested with `$C00B`. For those cores write the words with `dc.w`.
- `.b` is the only size. An, Ax and Ay are `a0`-`a7`, Dm and Dn are `d0`-`d7`.
- The form that stock vasm has, `tex.b a2,a3,a4,#256,d1`, is an error now: its third word had another
  layout that the decoder sheet doesn't have.

## Added in ApolloCrossDev: no D8-D31 as the source of MOVEA, ADDA or SUBA (2026-12-31)

`vasm2_0g-apollo-bank-address-register.patch`, applied after the four above:

- `movea`, `adda` and `suba` (also written `move`, `add` and `sub`) from `e0`-`e23` (D8-D31) to an
  address register are an error now. vasm wrote a BANK prefix, but the core doesn't use it there: MOVEA
  takes D0-D7, and ADDA and SUBA can write to another address register. Tested on core 13083 and 13067.
  Copy the value to D0-D7 first.
- `cmpa` from `e0`-`e23` works, and so does an address register as the source with `e0`-`e23` as the
  destination.

## Added in ApolloCrossDev: the instructions of the decoder sheet (2027-01-01)

`vasm2_0g-apollo-decoder-sheet.patch`, applied after the five above. The names, operands and words come
from the 68080 decoder sheet of core 13083 (ApolloKnowledgeBase, `core/cpu-68080/decoder/`):

- **New, 128-bit vector unit** (V0-V31): `vand` `vor` `veor` `vandn` `vnor` `bsel` `vadd.b/.w` `vsub.b/.w`
  `vaddus.b/.w` `vsubus.b/.w` `vavg.b` `vmul88` `vmula` `vmulhw` `vmullw` `vlsl1` `vlsr1` `mergeb/w/l`
  `splatb/w/l` `packuswb` `unpackbusw` `packpix` `unpackpix` `c2p` `p2c` `storemask` `vloadm` `vstorem`
  `dataldm` `datastm` `addrldm` `addrstm`.
- **New, integer unit**: `vmove8` `vmove16` `vmove16.bm` `vmove16.wm` `vmove16c` `vmove16c.bm` `vmove16c.wm`
  `clr8` `clr16` `maac` `msac` `maaac` `masac` `mssac`.
- **New words**: `movs`, `movz` and `move2` had the opcodes of older cores. `movex` and `moveh` reach D0-D31
  without BANK.
- **Error 2078** for what the sheet doesn't have: all 64-bit AMMX instructions (`load`, `store`, `storem3`,
  `vperm`, `pand` and the others), `clr.q`, `abs`, `min`, `max`, `andn`, `movex` with an address register,
  and the B-register forms other than LEA, ADDQ, SUBQ and CMP. `load (a0),d1` gave only a warning and no
  code before, because LOAD is also a Devpac directive: that is an error too now.

How to write the operands:

| Operand | Written as |
|---|---|
| V registers | `v0`-`v31`; a list `v2-v5`; a pair `v4:v5` or only `v4` |
| D8-D31 in the new instructions | `d8`-`d31` or vasm's `e0`-`e23` |
| A8-A15 in `addrldm` and `addrstm` | `a8`-`a15` or vasm's `b0`-`b7` |
| Shift in the MAC group | `masac d1,d2<<,acc0,acc1`, or `>>` |
| Memory, vector unit | `(An)`, `(An)+`, `-(An)`, `d16(An)`, `d8(An,Xn)` |
| Memory, source of `vmove8/16` | `(An)`, `(An)+`, `-(An)`, `d16(An)`, absolute long |
| Memory, destination of `vmove8/16` | `(An)`, `(An)+`, `-(An)` |
| Immediate | 64 bits for both halves of a V register; `splatb/w/l` take one byte, word or long |

`decoder-sheet-forms.txt` is a plain list of 2089 lines with the words of each. `decoder-sheet-forms.py`
makes it from the sheet's bit patterns, not from vasm, so it can test any assembler. `check-vasm.sh`
assembles all of it.

## Added in ApolloCrossDev: the new FPU instructions of the decoder sheet (2027-01-01)

`vasm2_0g-apollo-new-fpu.patch`, applied after the six above. These are the `$FCxx` instructions, which reach
FP0-FP31 without BANK. Before, `fadd fp1,fp2,fp3` gave a BANK prefix and the old FADD, without a warning.

| Instruction | Operands |
|---|---|
| `fadd` `fsub` `fmul` `fdiv` | `<ea>,FPb,FPd`: always three operands |
| `fsqrtn` `fnegn` `fabsn` `fintn` `fintrzn` | `<ea>,FPd` |
| `fcmpn`, `ftstn` | `<ea>,FPb` and `<ea>` |
| `fload`, `fstore` | `<ea>,FPd` and `FPb,<ea>` |
| `fstorerz.l`, `fstoreurz.l` | `FPb,<ea>` |
| `floadm.d`, `fstorem.d` | `<ea>,FPn-FPm` and `FPn-FPm,<ea>` |

- `<ea>` is FP0-FP31 (no size or `.x`), D0-D7 (`.l` `.s`), memory or an immediate (`.l` `.s` `.d`). Memory without a
  size is an error. `fstore` writes to D0-D7 or memory.
- The names with `n` are those of our GNU as. `fsqrt`, `fneg`, `fabs`, `fint`, `fintrz`, `fcmp` and `ftst` without
  the `n` stay the old instructions; they become the new ones only when a register is FP8-FP31
  (`fneg fp1,fp20`), which the old ones can't reach.
- Error 2078 for every FPU instruction with BANK (`e0`-`e23` as an operand): the FPU never takes BANK.
- `fstorerz.l` and `fstoreurz.l` (`FPb,<ea>`, D0-D7 or memory) store a signed or unsigned long, rounded to zero.
  The names are those of our GNU as. They need core 13083: on earlier cores they gave wrong results. A negative value
  in `fstoreurz.l` gives the signed result (-1 gives `$FFFFFFFF`).
- Refused: `fstore` to an FP register (use `fload`; the sheet has no such form), `floadm` and `fstorem` in `.l` and
  `.s`, and `.d` with a data register.
