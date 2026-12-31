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
#  other CPUs are unchanged
c ctrl "-m68020 add.l stays add.l"                   -m68020 d2bc000003e8 "	add.l	#1000,d1"
c ctrl "-m68020 label destination stays abs.l"       -m68020 13f001b0 "	move.b	(table.l,d0.w),dest"
[ $fail = 0 ] && echo "ALL PASS" || echo "$fail FAILED"
exit $((fail>0))
