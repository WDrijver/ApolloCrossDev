#!/bin/bash
# check-vasm.sh <path to vasmm68k_mot>
# Assembles small cases and compares the bytes. "fix" cases fail on stock 2.0g,
# "ctrl" cases must pass on stock and patched builds alike.
V=${1:?usage: check-vasm.sh <path to vasmm68k_mot>}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail=0
c() { # kind name cpu expected-hex source-line [source-line]
  local kind=$1 name=$2 cpu=$3 want=$4 got; shift 4
  { echo "	section	code,code"; printf '%s\n' "$@"
    printf '	rts\ntable:	dc.b	1,2,3,4\ndest:	dc.l	0\n'; } > "$T/t.s"
  if ! "$V" -quiet "$cpu" -Fbin -o "$T/t.bin" "$T/t.s" >"$T/log" 2>&1; then
    echo "FAIL $kind $name: assembler error"; head -3 "$T/log"; fail=$((fail+1)); return
  fi
  got=$(od -An -v -tx1 "$T/t.bin" | tr -d ' \n'); got=${got:0:${#want}}
  if [ "$got" = "$want" ]; then echo "PASS $kind $name ($want)"
  else echo "FAIL $kind $name: got $got, want $want"; fail=$((fail+1)); fi
}
r() { # name cpu source-line: vasm must refuse the line
  printf '%s\n' "$3" > "$T/t.s"
  if "$V" -quiet "$2" -Fbin -o "$T/t.bin" "$T/t.s" >"$T/log" 2>&1
  then echo "FAIL fix  $1: accepted"; fail=$((fail+1)); else echo "PASS fix  $1 (refused)"; fi
}
#  PC-relative destinations are opt-in (OPT OA+) on -m68080
c fix  "move.b full-format source,label stays abs.l" -m68080 13f001b0 "	move.b	(table.l,d0.w),dest"
c fix  "addq.l #1,label stays abs.l"                 -m68080 52b9     "	addq.l	#1,dest"
c ctrl "OPT OA+ still gives (d16,PC)"                -m68080 15f001b0 "	opt	oa+" "	move.b	(table.l,d0.w),dest"
#  sub.l/subi.l #w must not become addiw.l #-w (inverted C and X)
c fix  "sub.l #1000,d1 stays sub"                    -m68080 92bc000003e8 "	sub.l	#1000,d1"
c fix  "subi.l #1000,d1 stays subi"                  -m68080 0481000003e8 "	subi.l	#1000,d1"
c ctrl "add.l #1000,d1 still becomes addiw.l"        -m68080 06c103e8     "	add.l	#1000,d1"
#  move.l #-128..127,Dn becomes moveq
c fix  "move.l #5,d0 becomes moveq"                  -m68080 7005 "	move.l	#5,d0"
c fix  "move.l #-128,d3 becomes moveq"               -m68080 7680 "	move.l	#-128,d3"
c ctrl "move.l #128,d4 stays move.l"                 -m68080 283c00000080 "	move.l	#128,d4"
#  MOVE3Q (sheet of core 13012): a long of -1 or 1 to 7 to memory, one word
c fix  "move3q #1,(a0)"                              -m68080 1250 "	move3q	#1,(a0)"
c fix  "move3q #-1,-(sp) writes field 0"             -m68080 1067 "	move3q	#-1,-(sp)"
c fix  "mov3q.l #7,d16(a0)"                          -m68080 1e680004 "	mov3q.l	#7,4(a0)"
c fix  "move3q #5,abs.l"                             -m68080 1a7912345678 "	move3q	#5,\$12345678"
c ctrl "move.l #1,(a0) stays move.l"                 -m68080 20bc00000001 "	move.l	#1,(a0)"
c ctrl "ColdFire mov3q is unchanged"                 -m5407  a350 "	mov3q	#1,(a0)"
r "move3q to a data register"                        -m68080 "	move3q	#1,d0"
r "move3q to an address register"                    -m68080 "	move3q	#1,a0"
r "move3q #0"                                        -m68080 "	move3q	#0,(a0)"
#  move.l with b0-b7: these opcodes are MOVE3Q and MOVE.B on core 13011+
r "move.l (a0)+,b0"                                  -m68080 "	move.l	(a0)+,b0"
r "move.l b0,(a0)+"                                  -m68080 "	move.l	b0,(a0)+"
r "move.l d0,b1"                                     -m68080 "	move.l	d0,b1"
#  TEX and REX (decoder sheet): Ay in bits 14-12 and Ax in bits 2-0 of word 3
c fix  "tex (a2,a3,a4*d0),d1"                        -m68080 fe32013e4003 "	tex	(a2,a3,a4*d0),d1"
c fix  "rex.b d1,(a2,a3,a4*d0)"                      -m68080 fe32013f4003 "	rex.b	d1,(a2,a3,a4*d0)"
c fix  "tex (a7,a6,a5*d4),d3"                        -m68080 fe37433e5006 "	tex	(a7,a6,a5*d4),d3"
r "tex.w: bytes only"                                -m68080 "	tex.w	(a2,a3,a4*d0),d1"
r "the old tex.b a2,a3,a4,#256,d1"                   -m68080 "	tex.b	a2,a3,a4,#256,d1"
#  D8-D31 (e0-e23) can't be the source of MOVEA, ADDA or SUBA: the core doesn't use BANK there
r "move.l e2,a1"                                     -m68080 "	move.l	e2,a1"
r "movea.w e2,a1"                                    -m68080 "	movea.w	e2,a1"
r "add.l e2,a1"                                      -m68080 "	add.l	e2,a1"
r "adda.w e23,a7"                                    -m68080 "	adda.w	e23,a7"
r "sub.l e2,a1"                                      -m68080 "	sub.l	e2,a1"
r "suba.w e2,a1"                                     -m68080 "	suba.w	e2,a1"
c ctrl "cmpa.l e2,a1 works"                          -m68080 7104b3c2 "	cmpa.l	e2,a1"
c ctrl "move.l a0,e3: AA is 0"                       -m68080 71012608 "	move.l	a0,e3"
c ctrl "add.l a0,e3: AA is 0"                        -m68080 7101d688 "	add.l	a0,e3"
#  the decoder sheet's instructions (core 13083): every line of decoder-sheet-forms.txt
L="$(dirname "$0")/decoder-sheet-forms.txt"
sed -E 's/ {2,}[0-9a-f]{4}( [0-9a-f]{4})* +;.*$//; s/^/	/' "$L" > "$T/t.s"
want=$(sed -E 's/^.* {2,}([0-9a-f]{4}( [0-9a-f]{4})*) +;.*$/\1/' "$L" | tr -d ' \n')
for o in -no-opt -opt-speed; do
  if "$V" -quiet -m68080 $o -Fbin -o "$T/t.bin" "$T/t.s" >"$T/log" 2>&1 && [ "$(od -An -v -tx1 "$T/t.bin" | tr -d ' \n')" = "$want" ]
  then echo "PASS fix  all $(wc -l < "$L" | tr -d ' ') forms of the decoder sheet, $o"
  else echo "FAIL fix  the forms of the decoder sheet, $o"; head -3 "$T/log"; fail=$((fail+1)); fi
done
r "vmove16 to d16(An): (An), (An)+, -(An) only"        -m68080 "	vmove16	(a0),(4,a1)"
r "vmove16 from d8(An,Xn)"                             -m68080 "	vmove16	(2,a0,d0),(a1)"
r "mergeb to a pair that is not one"                   -m68080 "	mergeb	v1,v2,v3:v5"
r "veor with data registers"                           -m68080 "	veor	d1,d2,d3"
#  not in the sheet: the 64-bit AMMX and other instructions of older cores
r "load (a0),d1"                                       -m68080 "	load	(a0),d1"
r "load.w #5,d1"                                       -m68080 "	load.w	#5,d1"
r "store d1,(a0)+"                                     -m68080 "	store	d1,(a0)+"
r "storem3 d1,d2,(a0)"                                 -m68080 "	storem3	d1,d2,(a0)"
r "vperm #\$01234567,d0,d1,d2"                          -m68080 "	vperm	#\$01234567,d0,d1,d2"
r "pand d0,d1,d2"                                      -m68080 "	pand	d0,d1,d2"
r "clr.q (a0)"                                         -m68080 "	clr.q	(a0)"
r "min.w d1,d0"                                        -m68080 "	min.w	d1,d0"
r "max.w d1,d0"                                        -m68080 "	max.w	d1,d0"
r "andn.l d1,d0"                                       -m68080 "	andn.l	d1,d0"
r "movex.l d0,a0"                                      -m68080 "	movex.l	d0,a0"
r "add.l d0,b1"                                        -m68080 "	add.l	d0,b1"
r "cmpa.l d1,b0"                                       -m68080 "	cmpa.l	d1,b0"
c fix  "movs.b (a0)+,d0: the opcode of the sheet"     -m68080 0e180014 "	movs.b	(a0)+,d0"
c fix  "move2.w (a0),d2:d3: the opcode of the sheet"  -m68080 0e502403 "	move2.w	(a0),d2:d3"
c ctrl "lea (a0),b1"                                 -m68080 4350 "	lea	(a0),b1"
c ctrl "moves.l d0,(a1)"                             -m68080 0e910800 "	moves.l	d0,(a1)"
#  the new FPU instructions: three operands, FP0-FP31. The old ones with two operands stay as they are
c fix  "fadd fp1,fp2,fp3: no BANK and old FADD"           -m68080 fc0123e8 "	fadd	fp1,fp2,fp3"
c fix  "fneg fp1,fp20"                                    -m68080 fc4114ed "	fneg	fp1,fp20"
c fix  "fnegn fp1,fp2"                                    -m68080 fc0112ed "	fnegn	fp1,fp2"
c ctrl "fadd fp1,fp2"                                     -m68080 f2000522 "	fadd	fp1,fp2"
c ctrl "fadd.x (a0),fp1"                                  -m68080 f21048a2 "	fadd.x	(a0),fp1"
c ctrl "fneg fp1,fp2"                                     -m68080 f200051a "	fneg	fp1,fp2"
c ctrl "ftst fp1"                                         -m68080 f200043a "	ftst	fp1"
c ctrl "fmove.d (a0),fp1"                                 -m68080 f2105480 "	fmove.d	(a0),fp1"
r "fadd (a0),fp1,fp2"                                  -m68080 "	fadd	(a0),fp1,fp2"
r "fadd.x (a0),fp1,fp2"                                -m68080 "	fadd.x	(a0),fp1,fp2"
r "fadd.w (a0),fp1,fp2"                                -m68080 "	fadd.w	(a0),fp1,fp2"
r "fadd.d d0,fp1,fp2"                                  -m68080 "	fadd.d	d0,fp1,fp2"
r "fadd.d fp1,fp2,fp3"                                 -m68080 "	fadd.d	fp1,fp2,fp3"
r "fadd fp1,fp20"                                      -m68080 "	fadd	fp1,fp20"
r "fadd fp1,e2,e3"                                     -m68080 "	fadd	fp1,e2,e3"
r "fadd fp1,e2"                                        -m68080 "	fadd	fp1,e2"
r "fmove.l e1,fp0"                                     -m68080 "	fmove.l	e1,fp0"
r "fsadd fp1,fp2,fp3"                                  -m68080 "	fsadd	fp1,fp2,fp3"
r "fstore fp1,fp2"                                     -m68080 "	fstore	fp1,fp2"
c fix  "fstorerz.l fp1,d1"                                -m68080 fc011082 "	fstorerz.l	fp1,d1"
c fix  "fstoreurz.l fp20,(a1)"                            -m68080 fc9140e2 "	fstoreurz.l	fp20,(a1)"
r "fstorerz.s fp1,d0"                                  -m68080 "	fstorerz.s	fp1,d0"
r "fstoreurz.l fp1,fp2"                                -m68080 "	fstoreurz.l	fp1,fp2"
r "fstorem.d fp3-fp1,(a0)"                             -m68080 "	fstorem.d	fp3-fp1,(a0)"
#  other CPUs are unchanged
c ctrl "-m68020 add.l stays add.l"                   -m68020 d2bc000003e8 "	add.l	#1000,d1"
c ctrl "-m68020 label destination stays abs.l"       -m68020 13f001b0 "	move.b	(table.l,d0.w),dest"
[ $fail = 0 ] && echo "ALL PASS" || echo "$fail FAILED"
exit $((fail>0))
