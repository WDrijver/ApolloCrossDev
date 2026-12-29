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

# PART 3: Clone Amiga-GCC
echo -e "\033[1m\033[37m3. Clone Amiga-GCC (Stefan -Bebbo- Franke)\033[0m\033[36m"
git clone --progress -b $BRANCH $MASTER 2>>$LOGFILES/part3_err.log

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

# Apply Patches from Ioannis Kouretsidis (@JohnStuggi)
echo -e "\033[0m\033[36m   * Applying Apollo 68080 Patches from Ioannis Kouretsidis (@JohnStuggi)\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/q4d-candidate.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/q7k-post-q4d-candidate.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# Apply Patches from Morten (@Morten)
echo -e "\033[0m\033[36m   * Applying Apollo 68080 Patches from Morten (@Morten)\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/opt-absolute-volatile-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/opt-pipeline-cc0-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/opt-shift-lsr-signext-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/opt-shift-jump-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/opt-elim-shift-count-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/postinc-size-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
git apply $ARCHIVES/patches/bbb-autoinc-direct-add-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k backend fix: dbne_hi/dbge_hi with the loop counter in an address register (cmp.w there is
# 32-bit: endless loops at -O2). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k dbra HI address-register fix\033[0m"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-dbra-hi-addrreg-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k backend fix: -mrtd crashed on every call (no call_pop patterns; bbb track_sp and
# notice_update_cc did not know them either). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k -mrtd call_pop fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-mrtd-call-pop.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k backend fix: sincos<mode>2_68881 had no constraint on its input operand (ICE in
# print_operand_address2 with -m68881 -ffast-math). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k sincos constraint fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-sincos-constraint-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k btst fix: a one-bit test on a value in memory tested the wrong byte
# (bit number below 0, e.g. "btst #-23,(a0)"). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k btst memory offset fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-btst-mem-offset-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# reload fix: a memory indirect operand on a stack slot (e.g. "add.l d2,([56,sp])") used the
# offset at function entry, also while a call's arguments were pushed (issue #27). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the reload memory indirect stack offset fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/reload-ind-equiv-offset-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: an insn already converted to a post increment was fixed up a second time by a later
# search in the same pass (wrong offsets, a needed lea deleted). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb auto-increment converted insn fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-autoinc-converted-insn-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: stores forget cached memory values they may overwrite.
echo -e "\033[0m\033[36m   * Applying the bbb invalidate_mem fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-invalidate-mem-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: an auto-increment fixup re-emitted an insn that no longer met its constraints
# (ICE "insn does not satisfy its constraints", issue #33). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb auto-increment fixup constraints fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-autoinc-fixup-constraints-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: propagate_moves put a copy behind the jump that ends a basic block
# (ICE in schedule_region, sched-rgn.c:3213). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb propagate_moves basic block boundary fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-propagate-moves-bb-boundary-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: propagate_moves gave a loop exit the wrong value of the moved register
# (issue #36). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb propagate_moves loop exit fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-propagate-moves-addr-exit-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb fix: opt_strcpy deleted a load that a skipped copy still reads (stale
# register, FreeType autohinter crash on the V4). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the bbb opt_strcpy skipped reader fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-strcpy-skipped-reader-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k peephole2: two copies through post-increment pointers were merged into
# one wide move even when the copies overlap (zlib inffast.c). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k peephole2 overlapping copy fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-peephole2-overlap-copy-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# bbb-opts: registers that only an exception handler reads lost their loads (-fbbb=e), so a C++
# program that catches an exception could crash. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception handler fix for bbb-opts"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/bbb-eh-handler-live-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# libgcc: catching an exception overwrote saved FPU registers. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception unwinder fix for FPU registers"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/libgcc-unwind-fpu-regs-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# Exception tables: a start on 4n+2 made the unwinder miss saved registers. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the exception table alignment fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/dwarf2out-eh-frame-align-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k setmem: the fill word for an inline memset with a fill byte of 0x80-0xFF
# overflowed an int; depending on the host compiler cc1 then hit an ICE. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the m68k memset fill word fix"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-setmem-fill-word-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k: -mnew-fpu, code for the three-operand FPU instructions ($FCxx/$FDxx) of the
# 68080 (core 12969 and newer), and the assembler/disassembler side in binutils. On by default
# for -m68080 with an FPU.
# See the patches' headers.
echo -e "\033[0m\033[36m   * Applying the m68k -mnew-fpu patches"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-new-fpu.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
cd $SOURCES/amiga-gcc/projects/binutils
git apply $ARCHIVES/patches/binutils-68080-new-fpu.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
cd $SOURCES/amiga-gcc/projects/newlib-cygwin
git apply $ARCHIVES/patches/newlib-new-fpu.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
cd $SOURCES/amiga-gcc/projects/libnix
git apply $ARCHIVES/patches/libnix-new-fpu.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
# The stack swap at startup changed a2: programs with their own __stack stopped before main(). See the patch's header.
git apply $ARCHIVES/patches/libnix-stackswap-regs-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
cd $SOURCES/amiga-gcc/projects/clib2
git apply $ARCHIVES/patches/clib2-new-fpu.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

echo -e "\033[0m\033[36m   * Overview of the Applied Patches:\033[0m"
git -C $SOURCES/amiga-gcc/projects/gcc diff --stat 

# clib2: arc4random() declared with another type than newlib's, so clib2 did not build
# (since clib2 3e42d58 of 2026-12-27). See the patch's header.
echo -e "\033[0m\033[36m   * Applying the clib2 arc4random type fix"
cd $SOURCES/amiga-gcc/projects/clib2
git apply $ARCHIVES/patches/clib2-arc4random-type-fix.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# ira: buffer overruns that crash it on macOS (FORTIFY trap, exit code 133, on every
# hunk file) and silently corrupt memory on Linux. See the patch's header.
echo -e "\033[0m\033[36m   * Applying the ira buffer overrun fixes\033[0m"
cd $SOURCES/amiga-gcc/projects/ira
git apply $ARCHIVES/patches/ira-macos-fortify-fixes.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

# m68k: -mmove3q, small constants to memory with MOVE3Q (no core stores correctly yet), and
# the assembler/disassembler side in binutils. Off by default. See the patches' headers.
echo -e "\e[0m\e[36mApplying the m68k -mmove3q patches\e[0m"
cd $SOURCES/amiga-gcc/projects/gcc
git apply $ARCHIVES/patches/m68k-move3q.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log
cd $SOURCES/amiga-gcc/projects/binutils
git apply $ARCHIVES/patches/binutils-68080-move3q.patch >>$LOGFILES/part4.log 2>>$LOGFILES/part4_err.log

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

# Build Assembler (vasm)
cd $ARCHIVES/vasm
# start clean: stale objects would be newer than the extracted sources, so make would keep them
rm -rf vasm
# vasm.tar = unmodified vasm 2.0g daily 2026-09-03 (licence: redistribution without modifications)
tar -xzf vasm.tar
cd vasm
# Apollo patches by Renaud Schweingruber (TuKo1982), see README-vasm-2.0g-apollo.md
# -m68080: label destinations only become (d16,PC) with OPT OA+
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-pcdest.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
# -m68080: sub.l #w stays sub (addiw.l #-w inverts C and X); move.l #-128..127,Dn becomes moveq
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-subflags-moveq.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
# -m68080: move3q; move.l with b0-b7 is an error, its opcodes are MOVE3Q and MOVE.B now
patch -p1 < $ARCHIVES/vasm/vasm2_0g-apollo-move3q.patch >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
make CPU=m68k SYNTAX=mot >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
cp -f vasmm68k_mot $PREFIX/bin/vasmm68k_mot >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
cp -f vobjdump $PREFIX/bin/vobjdump >>$LOGFILES/vasm.log 2>>$LOGFILES/vasm_err.log
cd $ARCHIVES/vasm
rm -rf vasm

# Build Linker (vlink)
cd $ARCHIVES/vlink
tar -xzf vlink.tar
cd vlink
make CPU=m68k >>$LOGFILES/vlink.log 2>>$LOGFILES/vlink_err.log
cp -f vlink $PREFIX/bin/vlink >>$LOGFILES/vlink.log 2>>$LOGFILES/vlink_err.log
cd $ARCHIVES/vlink
rm -rf vlink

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
  env PATH=$PREFIX/bin:$PATH make CC="$PREFIX/bin/$TARGET-gcc -mno-new-fpu" "$@"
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

# Porting libs built from source (same CPU/FPU/libc as the Makefile template)
LIB_CFLAGS="-O2 -m68080 -m68881 -noixemul -fomit-frame-pointer"
LIB_ENV="PATH=$PREFIX/bin:$PATH CC=$PREFIX/bin/$TARGET-gcc AR=$PREFIX/bin/$TARGET-ar RANLIB=$PREFIX/bin/$TARGET-ranlib STRIP=$PREFIX/bin/$TARGET-strip"
LIB_CONF="--host=$TARGET --prefix=$PREFIX/$TARGET --disable-shared --enable-static"
LIB_DEPS="CPPFLAGS=-I$PREFIX/$TARGET/include LDFLAGS=-L$PREFIX/$TARGET/lib"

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

echo -e "\033[0m\033[36m  * MiniZip\033[0m"
cd $SOURCES/zlib-source/contrib/minizip
CC=$PREFIX/bin/m68k-amigaos-gcc \
AR=$PREFIX/bin/m68k-amigaos-ar \
RANLIB=$PREFIX/bin/m68k-amigaos-ranlib \
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libminizip.a $PREFIX/$TARGET/lib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * Ogg\033[0m"
lib_unpack vorbis libogg-1.3.6.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" ./configure $LIB_CONF >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C src install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C include install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-pkgconfigDATA >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * Vorbis\033[0m"
lib_unpack vorbis libvorbis-1.3.7.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS ./configure $LIB_CONF --with-ogg=$PREFIX/$TARGET --disable-oggtest --disable-docs --disable-examples >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C lib install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make -C include install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libvorbis libvorbisenc libvorbisfile" -C lib install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-pkgconfigDATA >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * PNG\033[0m"
lib_unpack SDL_images libpng-1.6.59.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS ./configure $LIB_CONF --disable-tools --disable-tests >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-pkgincludeHEADERS install-nodist_pkgincludeHEADERS install-pkgconfigDATA install-header-links install-library-links >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libpng16 libpng" install-libLTLIBRARIES install-library-links >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * JPEG\033[0m"
lib_unpack SDL_images jpegsrc.v9f.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" ./configure $LIB_CONF >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-includeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -f jconfig.h $PREFIX/$TARGET/include >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libjpeg" install-libLTLIBRARIES >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * FreeType2\033[0m"
lib_unpack freetype2 freetype-2.14.3.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS CC_BUILD=cc ./configure $LIB_CONF --enable-freetype-config --with-zlib=yes --with-png=no --with-bzip2=no --with-brotli=no --with-harfbuzz=no >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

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

echo -e "\033[0m\033[36m  * SDL_ttf\033[0m"
lib_unpack SDL_ttf SDL_ttf-2.0.11.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS SDL_CONFIG=$PREFIX/bin/$TARGET-sdl-config ./configure $LIB_CONF --disable-sdltest --without-x --with-freetype-prefix=$PREFIX/$TARGET >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-libSDL_ttfincludeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
old_fpu_copy "libSDL_ttf" install-libLTLIBRARIES >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * SDL_image\033[0m"
lib_unpack SDL_images SDL_image-1.2.12.tar.gz
env $LIB_ENV CFLAGS="$LIB_CFLAGS" $LIB_DEPS SDL_CONFIG=$PREFIX/bin/$TARGET-sdl-config LIBPNG_CFLAGS=-I$PREFIX/$TARGET/include/libpng16 LIBPNG_LIBS="-lpng16 -lz" LIBS="-lz -lm" ./configure $LIB_CONF --disable-sdltest --without-x --disable-png-shared --disable-jpg-shared --disable-tif --disable-webp >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
make install-libLTLIBRARIES install-libSDL_imageincludeHEADERS >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

echo -e "\033[0m\033[36m  * MPEGA (Dynamic)\033[0m"
cd $ARCHIVES/MPEGA-source/include
cp -r -f clib/* $PREFIX/$TARGET/include/clib >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
cp -r -f libraries/* $PREFIX/$TARGET/include/libraries >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
$PREFIX/bin/fd2pragma -i fd/mpega.fd -c clib/mpega_protos.h -s 38 -t $PREFIX/$TARGET/include/proto >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log
$PREFIX/bin/fd2pragma -i fd/mpega.fd -c clib/mpega_protos.h -s 40 -t $PREFIX/$TARGET/include/inline >>$LOGFILES/part6.log 2>>$LOGFILES/part6_err.log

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

# PART 7: NDK
echo -e "\033[1m\033[37m7. Development Kits\033[0m\033[36m"
cd $PREFIX/$TARGET
git clone --progress https://github.com/WDrijver/DevPac >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log
cd $ARCHIVES
cp -r -f P96/* $PREFIX/$TARGET/include >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log
cp -r -f cmake/* $PREFIX/lib >>$LOGFILES/part7.log 2>>$LOGFILES/part7_err.log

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