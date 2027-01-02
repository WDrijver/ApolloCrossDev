#!/bin/bash
# ApolloCrossDev Primary Install Script v1.2 - MacOS

#Clear Terminal
printf '\33c\e[3J'

VERSION=1.2
CPU=-j16

WORKSPACE="`pwd`"
COMPILERS=Compilers
PROJECTS=Projects
COMPILER=GCC-6.50-Dev
TARGET=m68k-amigaos
PREFIX=$WORKSPACE/$COMPILERS/$COMPILER

MASTER=https://github.com/WDrijver/amiga-gcc
BRANCH=amiga-gcc-stable

ARCHIVES=$WORKSPACE/$COMPILERS/_archives
LOGFILES=$PREFIX/_logs
BUILDS=$PREFIX/_builds
SOURCES=$PREFIX/_sources

# fail "<part>" <log> "<reason>": say which part failed and where its log is, then stop with an error code
fail() {
  echo -e "\n\033[1m\033[31mFAILED: $1\033[0m"
  echo -e "  $3"
  if [ -s "$2" ]; then
    echo "  Log: $2 (last lines:)"
    tail -n 40 "$2" | tr '\r' '\n' | grep -v '% (' | tail -n 8 | cut -c1-200 | sed 's/^/    /'
  fi
  echo "  The installation is NOT complete."
  exit 1
}
# need "<part>" <log> <files>: stop when a part did not make these files. The logs of a good
# build have harmless errors too, so the results count and not the messages.
need() {
  local part=$1 log=$2 f missing=
  shift 2
  for f in "$@"; do [ -s "$f" ] || missing="$missing\n    $f"; done
  [ -z "$missing" ] || fail "$part" "$log" "Not made:$missing"
}

# apply_patch <file in _archives/patches>: call it in the source folder that the patch is for
apply_patch() {
  git apply $ARCHIVES/patches/$1 >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log ||
    fail "4. Patch $1" $LOGFILES/part4_err.log "The patch does not apply."
}

# make and configure cannot build in a folder with a space in its name
case $WORKSPACE in *[[:space:]]*)
  fail "0. Folder" "" "The path of this folder has a space in it: $WORKSPACE\n  Move ApolloCrossDev to a folder without spaces." ;;
esac

export PATH=$PREFIX/bin:$PATH

# sudo only when a full Xcode is selected and its licence is not accepted yet
# (ApolloOS-R10-Dev tools/setup.sh accepts it in its step 2: no password here)
case $(xcode-select -p 2>/dev/null) in
    *.app/Contents/Developer) xcodebuild -license check >/dev/null 2>&1 || sudo xcodebuild -license accept >/dev/null ;;
esac
export PATH=$(brew --prefix bison)/bin:$PATH

# ApolloCrossDev Secondary Install Script v1.2 - MacOS

# INIT Terminal
clear
echo -e "\033[1m\033[37m########## \033[31mApollo\033[1;30mCrossDev \033[36m$EDITION\033[30m v$VERSION \033[37m ###########\033[0m\033[36m"
echo -e "\033[1m\033[37m#"
echo -e "\033[1m\033[37m# \033[0mBuilding with CPU=$CPU | If Build fails set CPU=-j1\033[0m\033[36m"
echo " "
echo -e "\033[1m\033[37m0. Sudo Password\033[0m"

# PART 1: Clean the House
echo -e "\033[1m\033[37m1. Clean the House\033[0m\033[36m"
rm -f -r $PREFIX >/dev/null
mkdir $PREFIX
rm -f -r $LOGFILES >/dev/null
mkdir -p $LOGFILES
rm -f -r $SOURCES >/dev/null
mkdir $SOURCES
cd $SOURCES

# PART 2: Update Linux Packages 
echo -e "\033[1m\033[37m2. Update Linux Packages\033[0m\033[36m"
brew install gcc@12 bash wget make lhasa gmp mpfr libmpc flex gettext gnu-sed texinfo make automake autoconf bison >>$LOGFILES/part2.log 2>>$LOGFILES/part2_err.log

# Homebrew's gcc-12 is older than macOS 27: it asks Apple's tools for a macOS version that does
# not exist and cannot build anything. Then name the version of this Mac.
host_gcc_works() {
  local d r
  d=$(mktemp -d)
  echo 'int main(void) { return 0; }' > "$d/t.c"
  gcc-12 "$d/t.c" -o "$d/t" >>$LOGFILES/part2.log 2>>$LOGFILES/part2_err.log; r=$?
  rm -rf "$d"
  return $r
}
if [ -z "$MACOSX_DEPLOYMENT_TARGET" ] && ! host_gcc_works; then
  export MACOSX_DEPLOYMENT_TARGET=$(sw_vers -productVersion | cut -d. -f1).0
  echo -e "\033[0m\033[36m   * gcc-12 needs MACOSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET on this macOS\033[0m"
fi
host_gcc_works || fail "2. Packages" $LOGFILES/part2_err.log "gcc-12 cannot build a small C program."
command -v gmake >/dev/null || fail "2. Packages" $LOGFILES/part2_err.log "gmake is missing."

# PART 3: Clone Amiga-GCC
echo -e "\033[1m\033[37m3. Clone Amiga-GCC (Stefan -Bebbo- Franke)\033[0m\033[36m"
git clone --progress -b $BRANCH $MASTER 2>>$LOGFILES/part3_err.log

need "3. Clone Amiga-GCC" $LOGFILES/part3_err.log $SOURCES/amiga-gcc/Makefile

# Part 4: Compile Amiga-GCC
echo -e "\033[1m\033[37m4. Compile Amiga-GCC\033[0m\033[36m"
cd $SOURCES/amiga-gcc
echo -e "\033[0m\033[36m   * Clean Amiga-GCC\033[0m"
CC=gcc-12 CXX=g++-12 gmake clean $CPU >>$LOGFILES/part4_clean.log 2>>$LOGFILES/part4_clean_err.log
echo -e "\033[0m\033[36m   * Clean ApolloCrossDev\033[0m"
CC=gcc-12 CXX=g++-12 gmake drop-prefix $CPU PREFIX=$PREFIX >>$LOGFILES/part4_dropprefix.log 2>>$LOGFILES/part4_dropprefix_err.log
echo -e "\033[0m\033[36m   * Clone Repos (>1 min)"
# -k: a repository gone upstream (vbcc's master branch, 2026-10) no longer stops the others
CC=gcc-12 CXX=g++-12 gmake update -k $CPU NDK=3.2 PREFIX=$PREFIX >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# Aminet can be down (502 on 2026-12-31): then the NDK is an empty file, and SDL stops without the AHI
# developer kit. Two mirrors have the same files. make skips a download when the file is there.
AMINET_FILES="96cabd4ad683dced632e147bf86dee0f50dcb1254386216c25c362916a6409bb dev/misc/NDK3.2.lha
de3571879210ad9ca179fbbc7a8c0591dfd0b673d6785657d8796fc1d7a147ec driver/audio/m68k-amigaos-ahidev.lha"
while read -r sum path; do
  lha=$SOURCES/amiga-gcc/download/${path##*/}
  for m in http://aminet.net https://ftp.fau.de/aminet http://mirrors.xmission.com/aminet; do
    shasum -a 256 "$lha" 2>/dev/null | grep -q "^$sum" && break
    wget --tries=2 --timeout=30 -O "$lha" $m/$path 2>>$LOGFILES/part4_err.log
  done
  shasum -a 256 "$lha" 2>/dev/null | grep -q "^$sum" || rm -f "$lha"
  need "4. Download ${path##*/} from Aminet" $LOGFILES/part4_err.log "$lha"
done <<< "$AMINET_FILES"

for r in gcc binutils newlib-cygwin libnix clib2 ira; do
  need "4. Clone Repos" $LOGFILES/part4_err.log $SOURCES/amiga-gcc/projects/$r/.git
done

# Apply Patches from Ioannis Kouretsidis (@JohnStuggi)
echo -e "\033[0m\033[36m   * Applying Apollo 68080 Patches from Ioannis Kouretsidis (@JohnStuggi)\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch q4d-candidate.patch
apply_patch q7k-post-q4d-candidate.patch

# Apply Patches from Morten (@Morten)
echo -e "\033[0m\033[36m   * Applying Apollo 68080 Patches from Morten (@Morten)\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch opt-absolute-volatile-fix.patch
apply_patch opt-pipeline-cc0-fix.patch
apply_patch opt-shift-lsr-signext-fix.patch
apply_patch opt-shift-jump-fix.patch
apply_patch opt-elim-shift-count-fix.patch
apply_patch postinc-size-fix.patch
apply_patch bbb-autoinc-direct-add-fix.patch

# m68k backend fix: dbne_hi/dbge_hi with the loop counter in an address register (cmp.w there is
# 32-bit: endless loops at -O2). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k dbra HI address-register fix\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-dbra-hi-addrreg-fix.patch

# m68k backend fix: -mrtd crashed on every call (no call_pop patterns; bbb track_sp and
# notice_update_cc did not know them either). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k -mrtd call_pop fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-mrtd-call-pop.patch

# m68k backend fix: sincos<mode>2_68881 had no constraint on its input operand (ICE in
# print_operand_address2 with -m68881 -ffast-math). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k sincos constraint fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-sincos-constraint-fix.patch

# m68k btst fix: a one-bit test on a value in memory tested the wrong byte
# (bit number below 0, e.g. "btst #-23,(a0)"). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k btst memory offset fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-btst-mem-offset-fix.patch

# reload fix: a memory indirect operand on a stack slot (e.g. "add.l d2,([56,sp])") used the
# offset at function entry, also while a call's arguments were pushed (issue #27). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the reload memory indirect stack offset fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch reload-ind-equiv-offset-fix.patch

# bbb fix: an insn already converted to a post increment was fixed up a second time by a later
# search in the same pass (wrong offsets, a needed lea deleted). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb auto-increment converted insn fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-autoinc-converted-insn-fix.patch

# bbb fix: stores forget cached memory values they may overwrite.
echo -e "\033[0m\033[36m   * Applying the bbb invalidate_mem fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-invalidate-mem-fix.patch

# bbb fix: an auto-increment fixup re-emitted an insn that no longer met its constraints
# (ICE "insn does not satisfy its constraints", issue #33). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb auto-increment fixup constraints fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-autoinc-fixup-constraints-fix.patch

# bbb fix: propagate_moves put a copy behind the jump that ends a basic block
# (ICE in schedule_region, sched-rgn.c:3213). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb propagate_moves basic block boundary fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-propagate-moves-bb-boundary-fix.patch

# bbb fix: propagate_moves gave a loop exit the wrong value of the moved register
# (issue #36). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb propagate_moves loop exit fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-propagate-moves-addr-exit-fix.patch

# bbb fix: opt_strcpy deleted a load that a skipped copy still reads (stale
# register, FreeType autohinter crash on the V4). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb opt_strcpy skipped reader fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-strcpy-skipped-reader-fix.patch

# m68k peephole2: two copies through post-increment pointers were merged into
# one wide move even when the copies overlap (zlib inffast.c). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k peephole2 overlapping copy fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-peephole2-overlap-copy-fix.patch

# bbb-opts: registers that only an exception handler reads lost their loads (-fbbb=e), so a C++
# program that catches an exception could crash. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception handler fix for bbb-opts"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-eh-handler-live-fix.patch

# libgcc: catching an exception overwrote saved FPU registers. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception unwinder fix for FPU registers"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch libgcc-unwind-fpu-regs-fix.patch

# Exception tables: a start on 4n+2 made the unwinder miss saved registers. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception table alignment fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch dwarf2out-eh-frame-align-fix.patch

# m68k setmem: the fill word for an inline memset with a fill byte of 0x80-0xFF
# overflowed an int; depending on the host compiler cc1 then hit an ICE. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k memset fill word fix"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-setmem-fill-word-fix.patch

# m68k: -mnew-fpu, code for the three-operand FPU instructions ($FCxx/$FDxx) of the
# 68080 (core 12969 and newer), and the assembler/disassembler side in binutils. On by default
# for -m68080 with an FPU.
# See the patches' headers.
echo -e "\033[0m\033[36m   * Applying the m68k -mnew-fpu patches"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-new-fpu.patch
cd $SOURCES/amiga-gcc/projects/binutils
apply_patch binutils-68080-new-fpu.patch
cd $SOURCES/amiga-gcc/projects/newlib-cygwin
apply_patch newlib-new-fpu.patch
cd $SOURCES/amiga-gcc/projects/libnix
apply_patch libnix-new-fpu.patch
# The stack swap at startup changed a2: programs with their own __stack stopped before main(). See the patch's header.
apply_patch libnix-stackswap-regs-fix.patch
cd $SOURCES/amiga-gcc/projects/clib2
apply_patch clib2-new-fpu.patch

echo -e "\033[0m\033[36m   * Overview of the Applied Patches:\033[0m"
git -C $SOURCES/amiga-gcc/projects/gcc diff --stat 

# clib2: arc4random() declared with another type than newlib's, so clib2 did not build
# (since clib2 3e42d58 of 2026-12-27). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the clib2 arc4random type fix"
cd $SOURCES/amiga-gcc/projects/clib2
apply_patch clib2-arc4random-type-fix.patch

# ira: buffer overruns that crash it on macOS (FORTIFY trap, exit code 133, on every
# hunk file) and silently corrupt memory on Linux. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the ira buffer overrun fixes\033[0m"
cd $SOURCES/amiga-gcc/projects/ira
apply_patch ira-macos-fortify-fixes.patch

# Wrong code and a compiler crash, found with random programs. See each patch's header:
# saved registers read back from the wrong place or at the wrong time (functions with a frame
# pointer), an "and" or "clr" dropped behind muls.w or bfins, a register that bfins writes used
# again as if it were unchanged, a register written too early for a shift,
# a byte of a value taken for all of it, an address taken for a small number, a constant dropped
# in front of a shift that needs it, a load through an address register that was not set yet,
# an offset of (a0)+ corrected too
# far, a store to a constant address dropped, a read through a register argument and a store
# swapped, and a crash of the scheduler with the new FPU.
echo -e "\033[0m\033[36m   * Applying the wrong code fixes (saved registers, known bits, constant addresses)"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch bbb-shrink-frame-fp-offset-fix.patch
apply_patch bbb-shrink-frame-exit-sp-fix.patch
apply_patch bbb-known-bits-word-write-fix.patch
apply_patch bbb-bfins-known-bits-fix.patch
apply_patch bbb-autoinc-new-value-fix.patch
apply_patch bbb-bfins-writes-register-fix.patch
apply_patch bbb-shift-temp-register-fix.patch
apply_patch bbb-partial-move-value-fix.patch
apply_patch bbb-known-bits-first-operand-fix.patch
apply_patch bbb-dead-constant-read-fix.patch
apply_patch reload-nested-input-fix.patch
apply_patch dse-constant-address-fix.patch
apply_patch alias-register-arguments-fix.patch
apply_patch haifa-max-issue-fpu-fix.patch

# m68k: -mmove3q, small constants to memory with MOVE3Q (no core stores correctly yet), and
# the assembler/disassembler side in binutils. Off by default. See the patches' headers.
echo -e "\e[0m\e[36mApplying the m68k -mmove3q patches\e[0m"
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-move3q.patch
# 68080 only: measured latencies, pairing, dbra and FPU loops. See the patches' headers.
apply_patch m68k-68080-fpu-latency.patch
apply_patch m68k-68080-pipeline.patch
apply_patch m68k-68080-dbra-counter.patch
apply_patch m68k-68080-fpu-unroll.patch
# bbb-opts.c: register sets for more than 31 registers, no change in the generated code. See the patch's header.
apply_patch m68k-bbb-wide-reg-masks.patch
# -mnew-fpu-regs= up to 32 (FP14-FP31), the default stays 8. See the patch's header.
apply_patch m68k-new-fpu-32-regs.patch
cd $SOURCES/amiga-gcc/projects/binutils
apply_patch binutils-68080-move3q.patch
# 68080: constants from -32768 to 32767 with MOVIW.L (4 bytes) instead of MOVE.L (6 bytes). See the patches' headers.
apply_patch binutils-68080-moviw.patch
cd $SOURCES/amiga-gcc/projects/gcc
apply_patch m68k-68080-moviw.patch
# bbb-opts: a byte move from an address register writes a word, and add.b to 0 is no move
apply_patch bbb-address-byte-move-fix.patch
apply_patch bbb-add-to-zero-fix.patch
# bbb-opts, pass h: the list of notes of a shift was used for two insns
apply_patch bbb-shift-notes-fix.patch
# -mprivate-regparm: parameters of private functions in registers (default for the 68080)
apply_patch m68k-private-regparm.patch
# libgcc: the unwinder counted on a parameter on the stack
apply_patch libgcc-unwind-return-address-fix.patch
# New FPU instructions: a pointer without a register needs an address register
apply_patch m68k-new-fpu-reload-address-fix.patch
# reload: the register with the value before a post-increment was taken for the pointer
apply_patch reload-postinc-inherit-fix.patch
# Bebbo's passes: a mask was deleted together with the clear it relied on
apply_patch bbb-elim-and-upper-bits-fix.patch
# Bebbo's passes: wrong idea of the bits in a sum, a clear was deleted
apply_patch bbb-sum-bits-fix.patch
# Bebbo's passes: a store with an index register lost the index
apply_patch bbb-add-move-index-fix.patch
# D8-D31 of the 68080 (-mnew-data-regs=32), off by default. See the patches' headers
apply_patch m68k-new-data-regs.patch
# Bebbo's passes: a register compared with itself lost its value
apply_patch bbb-cmp-same-register-fix.patch
# reload: an argument of a call in a register could get lost
apply_patch reload-call-argument-fix.patch
# move16 and clr16 for block copies and clears with -m68080
apply_patch m68k-68080-move16.patch

# Parameter registers: only registers 0 to 31 have a bit in the list
apply_patch m68k-arg-reg-number-fix.patch
# Operands an expression does not have (compiler crash on Linux)
apply_patch bbb-operand-checks-fix.patch
apply_patch sched-epilogue-note-fix.patch
# Which registers of D8-D31 and FP8-FP31 a function keeps for its caller (-msaved-regs=), none by default.
# See the patches' headers.
apply_patch m68k-saved-regs.patch
cd $SOURCES/amiga-gcc/projects/binutils
apply_patch binutils-68080-data-regs.patch
apply_patch binutils-68080-clr16.patch
apply_patch binutils-68080-datastm.patch

# Apply Patches for ISL
echo -e "\033[0m\033[36m   * Applying Patches for ISL\033[0m"
cd $ARCHIVES/isl
cp -f * $SOURCES/amiga-gcc/projects/gcc/gcc

# Build Compiler
cd $SOURCES/amiga-gcc
echo -e "\033[0m\033[36m   * Build Amiga-GCC (be patient)\033[0m"
CC=gcc-12 CXX=g++-12 gmake all -k $CPU NDK=3.2 SHELL=$(brew --prefix)/bin/bash PREFIX=$PREFIX >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
echo -e "\033[0m\033[36m   * Add LibDebug\033[0m"
CC=gcc-12 CXX=g++-12 gmake libdebug $CPU PREFIX=$PREFIX >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

need "4. Build Amiga-GCC" $LOGFILES/part4.log \
  $PREFIX/bin/$TARGET-{as,ld,ar,ranlib,objdump,gcc,g++} $PREFIX/libexec/gcc/$TARGET/6.5.0b/{cc1,cc1plus} \
  $PREFIX/lib/gcc/$TARGET/6.5.0b/libgcc.a $PREFIX/lib/gcc/$TARGET/6.5.0b/libstdc++.a $PREFIX/lib/gcc/$TARGET/6.5.0b/libm020/libm881/libnfpu/{libgcc,libstdc++}.a \
  $PREFIX/$TARGET/lib/{libc,libm,libamiga,libdebug}.a $PREFIX/$TARGET/lib/libm020/libm881/libnfpu/{libc,libm}.a \
  $PREFIX/$TARGET/libnix/lib/libnix20.a $PREFIX/$TARGET/libnix/lib/libm020/libm881/libnfpu/libnix20.a \
  $PREFIX/$TARGET/clib2/lib/libc.a $PREFIX/$TARGET/clib2/lib/libm020/libm881/libnfpu/libc.a \
  $PREFIX/bin/{fd2pragma,fd2sfd,sfdc,ira} $PREFIX/lib/libSDL.a

# Build Assembler (vasm)
cd $ARCHIVES/vasm
# start clean: stale objects would be newer than the extracted sources, so make would keep them
rm -rf vasm
# vasm.tar = unmodified vasm 2.0g daily 2026-09-03 (licence: redistribution without modifications)
tar -xzf vasm.tar
cd vasm
# Apollo patches by Renaud Schweingruber (TuKo1982), see README-vasm-2.0g-apollo.md
# -m68080: label destinations only become (d16,PC) with OPT OA+
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-pcdest.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-pcdest.patch" $LOGFILES/vasm.log "The patch does not apply."
# -m68080: sub.l #w stays sub (addiw.l #-w inverts C and X); move.l #-128..127,Dn becomes moveq
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-subflags-moveq.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-subflags-moveq.patch" $LOGFILES/vasm.log "The patch does not apply."
# -m68080: move3q; move.l with b0-b7 is an error, its opcodes are MOVE3Q and MOVE.B now
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-move3q.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-move3q.patch" $LOGFILES/vasm.log "The patch does not apply."
# -m68080: tex and rex as in the decoder sheet, tex (a2,a3,a4*d0),d1; the old tex with five operands is gone
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-tex-rex.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-tex-rex.patch" $LOGFILES/vasm.log "The patch does not apply."
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-bank-address-register.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-bank-address-register.patch" $LOGFILES/vasm.log "The patch does not apply."
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-decoder-sheet.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-decoder-sheet.patch" $LOGFILES/vasm.log "The patch does not apply."
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-new-fpu.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log || fail "4. Patch vasm2_0g-apollo-new-fpu.patch" $LOGFILES/vasm.log "The patch does not apply."
make CPU=m68k SYNTAX=mot >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
# amiga-gcc installs its own: remove it, so that a failed build here is noticed
rm -f $PREFIX/bin/{vasmm68k_mot,vobjdump}
cp -f vasmm68k_mot $PREFIX/bin/vasmm68k_mot >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
cp -f vobjdump $PREFIX/bin/vobjdump >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
cd $ARCHIVES/vasm
rm -rf vasm

need "4. Build vasm" $LOGFILES/vasm_err.log $PREFIX/bin/{vasmm68k_mot,vobjdump}

# Build Linker (vlink)
cd $ARCHIVES/vlink
tar -xzf vlink.tar
cd vlink
make CPU=m68k >>$LOGFILES/vlink.log 2>>$LOGFILES/vlink_err.log
rm -f $PREFIX/bin/vlink
cp -f vlink $PREFIX/bin/vlink >>$LOGFILES/vlink.log 2>>$LOGFILES/vlink_err.log
cd $ARCHIVES/vlink
rm -rf vlink

need "4. Build vlink" $LOGFILES/vlink_err.log $PREFIX/bin/vlink

# Part 5: MUI
echo -e "\033[1m\033[37m5. Adding MUI5\033[0m\033[36m"
cd $SOURCES/amiga-gcc
CC=gcc-12 CXX=g++-12 gmake sdk=mui $CPU PREFIX=$PREFIX >>$LOGFILES/part5.log 2>>$LOGFILES/part5_err.log
cp -r -f $SOURCES/amiga-gcc/build/mui/SDK/MUI/C/include/mui/* $PREFIX/$TARGET/include/mui >>$LOGFILES/part5.log 2>>$LOGFILES/part5_err.log
# MUI 3.8 is muimaster.library 19: lower MUI5's MUIMASTER_VMIN (20) so programs also open on MUI 3.8
perl -pi -e 's/^(#define MUIMASTER_VMIN\s+)20\b/${1}19/' $PREFIX/$TARGET/include/libraries/mui.h >>$LOGFILES/part5.log 2>>$LOGFILES/part5_err.log

# Copy proto headers to be compatible with Amiga-GCC (MacOS only)
cd $ARCHIVES/proto
cp -r -f *.h $PREFIX/$TARGET/include/proto >>$LOGFILES/part5.log 2>>$LOGFILES/part5_err.log

need "5. MUI5" $LOGFILES/part5_err.log $PREFIX/$TARGET/include/libraries/mui.h $PREFIX/$TARGET/include/mui/Urltext_mcc.h $PREFIX/$TARGET/lib/libmui.a

# Part 6: PortLibs (amiga-gcc takes care of Open-GL, SDL and GDB - we add Freetype, ZLib and BZip2)
echo -e "\033[1m\033[37m6. Adding Porting Libs: "
cd $PREFIX

echo -e "\033[0m\033[36m  * GL\033[0m"
cp -r -f $PREFIX/include/GL $PREFIX/$TARGET/include/GL >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
echo -e "\033[0m\033[36m  * GDB\033[0m"
cp -r -f $PREFIX/include/gdb $PREFIX/$TARGET/include/GDB >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * SDL\033[0m"
cp -r -f $PREFIX/include/SDL $PREFIX/$TARGET/include/SDL >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f $PREFIX/lib/libSDL* $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

# -m68080 -m68881 means the new FPU instructions, which need core 12969 or newer.
# So a library with FPU code gets two copies, and the linker takes the right one:
#   lib/libm020/libm881/libnfpu  for -m68080 -m68881
#   lib                          for -mno-new-fpu and for other CPUs, as before
NFPU_LIB=$PREFIX/$TARGET/lib/libm020/libm881/libnfpu
mkdir -p $NFPU_LIB
# old_fpu_copy "<libraries>" <make arguments>: call it in the source folder of installed
# libraries. Moves them to $NFPU_LIB, then builds and installs the copy for -mno-new-fpu.
old_fpu_copy() {
  for l in $1; do mv -f $PREFIX/$TARGET/lib/$l.a $NFPU_LIB; done
  shift
  make clean
  make CC="$PREFIX/bin/$TARGET-gcc -mno-new-fpu" "$@"
}

# SDL itself: amiga-gcc builds it for the 68030. It is in $PREFIX/lib too, which the linker
# searches first, so the new copy goes to both places
mkdir -p $PREFIX/lib/libm020/libm881/libnfpu
for d in $SOURCES/amiga-gcc/build*/libSDL12; do
  make -C $d clean >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
  make -C $d CPU=68080 PREFX=$PREFIX PREF=$PREFIX >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
  cp -f $d/libSDL.a $NFPU_LIB >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
  cp -f $d/libSDL.a $PREFIX/lib/libm020/libm881/libnfpu >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
done

need "6. SDL" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB,$PREFIX/lib/libm020/libm881/libnfpu}/libSDL.a $PREFIX/$TARGET/include/SDL/SDL.h

# Porting libs built from source (same CPU/FPU/libc as the Makefile template)
LIB_CFLAGS="-O2 -m68080 -m68881 -noixemul -fomit-frame-pointer"
# No PATH in here: it is not quoted when used, so a PATH with a space in it would break
LIB_ENV="CC=$PREFIX/bin/$TARGET-gcc AR=$PREFIX/bin/$TARGET-ar RANLIB=$PREFIX/bin/$TARGET-ranlib STRIP=$PREFIX/bin/$TARGET-strip"
LIB_CONF="--host=$TARGET --prefix=$PREFIX/$TARGET --disable-shared --enable-static"
LIB_DEPS="CPPFLAGS=-I$PREFIX/$TARGET/include LDFLAGS=-L$PREFIX/$TARGET/lib"
# A pkg-config of this computer looks in our folder only: freetype-config and the configure
# scripts ask it, and it knows neither our FreeType nor that the PC's own libraries are no use here
export PKG_CONFIG_LIBDIR=$PREFIX/$TARGET/lib/pkgconfig
unset PKG_CONFIG_PATH

# lib_unpack <archive dir> <tarball>: extract into $SOURCES and cd into it
lib_unpack() {
  cd $SOURCES && tar -xzf $ARCHIVES/$1/$2 && cd $SOURCES/$(tar -tzf $ARCHIVES/$1/$2 | head -1 | cut -d/ -f1)
}

echo -e "\033[0m\033[36m  * ZLib\033[0m"
mkdir -p $SOURCES/zlib-source
cp -r -f $ARCHIVES/zlib-source/* $SOURCES/zlib-source
cd $SOURCES/zlib-source
CC=$PREFIX/bin/m68k-amigaos-gcc \
AR=$PREFIX/bin/m68k-amigaos-ar \
RANLIB=$PREFIX/bin/m68k-amigaos-ranlib \
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libz.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r zlib.h $PREFIX/$TARGET/include >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r zconf.h $PREFIX/$TARGET/include >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. ZLib" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libz.a $PREFIX/$TARGET/include/{zlib,zconf}.h

echo -e "\033[0m\033[36m  * MiniZip\033[0m"
cd $SOURCES/zlib-source/contrib/minizip
CC=$PREFIX/bin/m68k-amigaos-gcc \
AR=$PREFIX/bin/m68k-amigaos-ar \
RANLIB=$PREFIX/bin/m68k-amigaos-ranlib \
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libminizip.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. MiniZip" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libminizip.a

echo -e "\033[0m\033[36m  * Ogg\033[0m"
lib_unpack vorbis libogg-1.3.6.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" ./configure $LIB_CONF >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C src install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C include install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-pkgconfigDATA >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. Ogg" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libogg.a $PREFIX/$TARGET/include/ogg/ogg.h

echo -e "\033[0m\033[36m  * Vorbis\033[0m"
lib_unpack vorbis libvorbis-1.3.7.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS ./configure $LIB_CONF --with-ogg=$PREFIX/$TARGET --disable-oggtest --disable-docs --disable-examples >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C lib install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C include install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libvorbis libvorbisenc libvorbisfile" -C lib install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-pkgconfigDATA >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. Vorbis" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/libvorbis{,enc,file}.a $PREFIX/$TARGET/include/vorbis/vorbisfile.h

echo -e "\033[0m\033[36m  * PNG\033[0m"
lib_unpack SDL_images libpng-1.6.59.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS ./configure $LIB_CONF --disable-tools --disable-tests >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-pkgincludeHEADERS install-nodist_pkgincludeHEADERS install-pkgconfigDATA install-header-links install-library-links >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libpng16 libpng" install-libLTLIBRARIES install-library-links >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. PNG" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/{libpng16,libpng}.a $PREFIX/$TARGET/include/png.h

echo -e "\033[0m\033[36m  * JPEG\033[0m"
lib_unpack SDL_images jpegsrc.v9f.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" ./configure $LIB_CONF >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-includeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -f jconfig.h $PREFIX/$TARGET/include >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libjpeg" install-libLTLIBRARIES >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. JPEG" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/libjpeg.a $PREFIX/$TARGET/include/{jpeglib,jconfig}.h

echo -e "\033[0m\033[36m  * FreeType2\033[0m"
lib_unpack freetype2 freetype-2.14.3.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS CC_BUILD=cc ./configure $LIB_CONF --enable-freetype-config --with-zlib=yes --with-png=no --with-bzip2=no --with-brotli=no --with-harfbuzz=no >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. FreeType2" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libfreetype.a $PREFIX/$TARGET/include/freetype2/ft2build.h

# amiga-gcc's SDL 1.2 ships no sdl-config, which SDL_mixer's configure needs: add a minimal one
cat > $PREFIX/bin/$TARGET-sdl-config <<SDLCONFIG
#!/bin/sh
# Minimal sdl-config for the amiga-gcc SDL 1.2 port (ApolloCrossDev)
prefix=$PREFIX/$TARGET
for a in "\$@"; do case "\$a" in
  --version) echo 1.2.14 ;;
  --prefix|--exec-prefix) echo "\$prefix" ;;
  --cflags) echo "-I\$prefix/include/SDL -D_GNU_SOURCE=1" ;;
  --libs|--static-libs) echo "-L\$prefix/lib -lSDL" ;;
esac; done
SDLCONFIG
chmod +x $PREFIX/bin/$TARGET-sdl-config

echo -e "\033[0m\033[36m  * SDL_mixer\033[0m"
mkdir -p $SOURCES/SDL_mixer
cp -r -f $ARCHIVES/SDL_mixer/* $SOURCES/SDL_mixer
cd $SOURCES/SDL_mixer
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS SDL_CONFIG=$PREFIX/bin/$TARGET-sdl-config ./configure $LIB_CONF --disable-sdltest --disable-music-cmd --disable-music-ogg-shared --disable-music-mod --disable-music-midi-fluidsynth --disable-music-flac --disable-music-mp3 >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
# library only: the playwave/playmus demos are not needed
make build/libSDL_mixer.la >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f build/.libs/libSDL_mixer.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f SDL_mixer.h $PREFIX/$TARGET/include/SDL >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libSDL_mixer" build/libSDL_mixer.la >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f build/.libs/libSDL_mixer.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. SDL_mixer" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/libSDL_mixer.a $PREFIX/$TARGET/include/SDL/SDL_mixer.h

echo -e "\033[0m\033[36m  * SDL_net\033[0m"
mkdir -p $SOURCES/SDL_net
cp -r -f $ARCHIVES/SDL_net/* $SOURCES/SDL_net
cd $SOURCES/SDL_net
CC=$PREFIX/bin/m68k-amigaos-gcc \
AR=$PREFIX/bin/m68k-amigaos-ar \
RANLIB=$PREFIX/bin/m68k-amigaos-ranlib \
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libSDL_net.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r *.h $PREFIX/$TARGET/include/SDL >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. SDL_net" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libSDL_net.a $PREFIX/$TARGET/include/SDL/SDL_net.h

echo -e "\033[0m\033[36m  * SDL_ttf\033[0m"
lib_unpack SDL_ttf SDL_ttf-2.0.11.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS SDL_CONFIG=$PREFIX/bin/$TARGET-sdl-config ./configure $LIB_CONF --disable-sdltest --without-x --with-freetype-prefix=$PREFIX/$TARGET >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-libSDL_ttfincludeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libSDL_ttf" install-libLTLIBRARIES >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. SDL_ttf" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/libSDL_ttf.a $PREFIX/$TARGET/include/SDL/SDL_ttf.h

echo -e "\033[0m\033[36m  * SDL_image\033[0m"
lib_unpack SDL_images SDL_image-1.2.12.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS SDL_CONFIG=$PREFIX/bin/$TARGET-sdl-config LIBPNG_CFLAGS=-I$PREFIX/$TARGET/include/libpng16 LIBPNG_LIBS="-lpng16 -lz" LIBS="-lz -lm" ./configure $LIB_CONF --disable-sdltest --without-x --disable-png-shared --disable-jpg-shared --disable-tif --disable-webp >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-libSDL_imageincludeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. SDL_image" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libSDL_image.a $PREFIX/$TARGET/include/SDL/SDL_image.h

echo -e "\033[0m\033[36m  * MPEGA (Dynamic)\033[0m"
cd $ARCHIVES/MPEGA-source/include
cp -r -f clib/* $PREFIX/$TARGET/include/clib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libraries/* $PREFIX/$TARGET/include/libraries >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
$PREFIX/bin/fd2pragma -i fd/mpega.fd -c clib/mpega_protos.h -s 38 -t $PREFIX/$TARGET/include/proto >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
$PREFIX/bin/fd2pragma -i fd/mpega.fd -c clib/mpega_protos.h -s 40 -t $PREFIX/$TARGET/include/inline >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. MPEGA" $LOGFILES/part6_err.log $PREFIX/$TARGET/include/{proto,inline}/mpega.h $PREFIX/$TARGET/include/libraries/mpega.h

echo -e "\033[0m\033[36m  * LUA\033[0m"
mkdir -p $SOURCES/lua
cp -r -f $ARCHIVES/lua/* $SOURCES/lua
cd $SOURCES/lua
CC=$PREFIX/bin/m68k-amigaos-gcc \
AR=$PREFIX/bin/m68k-amigaos-ar \
RANLIB=$PREFIX/bin/m68k-amigaos-ranlib \
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f liblua.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
mkdir -p $PREFIX/$TARGET/include/lua
cp -r *.h $PREFIX/$TARGET/include/lua >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
# its Makefile says -m68040: the same again with the new FPU instructions
make clean >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make CC=$PREFIX/bin/$TARGET-gcc AR=$PREFIX/bin/$TARGET-ar RANLIB=$PREFIX/bin/$TARGET-ranlib MYCFLAGS=-m68080 liblua.a >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -f liblua.a $NFPU_LIB >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

need "6. Lua" $LOGFILES/part6_err.log {$PREFIX/$TARGET/lib,$NFPU_LIB}/liblua.a $PREFIX/$TARGET/include/lua/lua.h

echo -e "\033[0m\033[36m  * Timidity\033[0m"
mkdir $SOURCES/timidity-source
cp -r -f $ARCHIVES/timidity-source/src/* $SOURCES/timidity-source
cd $SOURCES/timidity-source
make -f Makefile.apollocrossdev >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp libtimidity.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
mkdir -p $PREFIX/$TARGET/include/timidity
cp -f *.h $PREFIX/$TARGET/include/timidity >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * ffmpeg\033[0m"
mkdir -p $PREFIX/$TARGET/include/ffmpeg
cp -r -f $ARCHIVES/ffmpeg/* $PREFIX/$TARGET/include

need "6. Timidity" $LOGFILES/part6_err.log $PREFIX/$TARGET/lib/libtimidity.a $PREFIX/$TARGET/include/timidity/common.h

# PART 7: NDK
echo -e "\033[1m\033[37m7. Development Kits\033[0m\033[36m"
cd $PREFIX/$TARGET
git clone --progress https://github.com/WDrijver/DevPac >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log
cd $ARCHIVES
cp -r -f P96/* $PREFIX/$TARGET/include >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log
cp -r -f cmake/* $PREFIX/lib >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log

need "7. Development Kits" $LOGFILES/part7_err.log $PREFIX/$TARGET/DevPac/Include $PREFIX/$TARGET/include/proto/Picasso96.h $PREFIX/lib/m68k-amigaos.cmake

# PART 8: Cleanup
echo -e "\033[1m\033[37m8. Cleanup\033[0m\033[36m"
rm -rf $SOURCES
cd $PREFIX
rm -rf info
rm -rf man

# FINISH
echo " "
echo -e "\033[1m\033[32mFINISHED\033[0m"
echo " "
exit