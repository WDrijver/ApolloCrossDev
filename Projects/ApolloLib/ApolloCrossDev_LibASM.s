***************************************************
* ApolloCrossDev Assembler Library                *
* 30-3-2026                                       *
***************************************************

* 1. ApolloFillBitMap		= Fill BitMap with 32-bit values
* 2. ApolloFillBlock		= Fill Block of Memory with 32-bit values (32-Byte Aligned)
* 3. ApolloFillColor		= Fill BitMap with Color values
* 4. ApolloCopyPicture		= Copy Source to Destination (Generic)
* 5. ApolloCopyPicture32	= Copy Source to Destination (32-Byte Aligned)
*
* The fill, endian swap and blit routines need core 12969 or newer (128-bit AMMX).

***************************************************
* 128-bit AMMX (core 12969 and newer)             *
***************************************************
* vasm does not know these instructions yet, so the macros below write the code words.
* The 64-bit AMMX (LOAD, STORE, VPERM, STOREM3, PMULA, PACK3216, UNPACK1632) is gone
* from core 12969: those opcodes now do something else or trap.
*
* A V register is a plain number, 0-15. <ea> is a V register (0-15) or one of the EA_
* values. d = result. V0-V15 are scratch: these routines do not save them.
* Counters are in Dn and the loops start with a bra.s to their dbra.
* The last block of a row is computed whole and stored in part with MOVE16C, so up to
* 22 bytes after a row or buffer (and 3 before it) are READ, never written.

EA_A0		EQU $10								* (a0)
EA_A1		EQU $11								* (a1)
EA_A0D		EQU $28								* d16(a0), offset = 4th argument
EA_A2D		EQU $2a								* d16(a2), offset = 4th argument

V_OP		MACRO								* op,ea,b,d
	dc.w $fe00|(\2),((\3)<<12)|((\4)<<8)|$40|(\1)
	ENDM
V_PACKPIX	MACRO								* ea,b,d	ea = 8 x R5G6B5 of d = p0 p1 p4 p5 and b = p2 p3 p6 p7 (ARGB)
	V_OP $07,\1,\2,\3
	ENDM
V_AND		MACRO								* ea,b,d	d = b & ea
	V_OP $08,\1,\2,\3
	ENDM
V_OR		MACRO								* ea,b,d	d = b | ea
	V_OP $09,\1,\2,\3
	ENDM
V_EOR		MACRO								* ea,b,d	d = b ^ ea
	V_OP $0a,\1,\2,\3
	ENDM
V_BSEL		MACRO								* ea,mask,d	d = ea where mask = 1, else d
	V_OP $0d,\1,\2,\3
	ENDM
V_BSELM		MACRO								* ea,mask,d,d16	V_BSEL with ea = d16(An)
	V_OP $0d,\1,\2,\3
	dc.w (\4)&$ffff
	ENDM
V_SUBW		MACRO								* ea,b,d	d = b - ea, 8 words
	V_OP $13,\1,\2,\3
	ENDM
V_ADDUSB	MACRO								* ea,b,d	d = b + ea, 16 bytes, stops at 255
	V_OP $14,\1,\2,\3
	ENDM
V_SUBUSW	MACRO								* ea,b,d	d = b - ea, 8 words, stops at 0
	V_OP $17,\1,\2,\3
	ENDM
V_MULA		MACRO								* ea,b,d	d = ea + (alpha of ea * b >> 8); d = b when that alpha is 255
	V_OP $19,\1,\2,\3
	ENDM
V_MULLW		MACRO								* ea,b,d	d = low word of b * ea, 8 words
	V_OP $1b,\1,\2,\3
	ENDM
V_UNPACKPIX	MACRO								* ea,d		d = p0 p1 p4 p5, d+1 = p2 p3 p6 p7 (ARGB, A = 0)
	V_OP $20,\1,0,\2
	ENDM
V_MERGEW	MACRO								* ea,b,d	d:d+1 = b0 ea0 b1 ea1 ... b7 ea7
	V_OP $23,\1,\2,\3
	ENDM
V_MERGELM	MACRO								* ea,b,d,d16	d:d+1 = b0 ea0 b1 ea1 b2 ea2 b3 ea3 (LONGs), ea = d16(An)
	V_OP $24,\1,\2,\3
	dc.w (\4)&$ffff
	ENDM
V_SPLATW	MACRO								* data register number,d
	dc.w $fe00|(\1),$c041|((\2)<<8)
	ENDM
V_SPLATWI	MACRO								* 16-bit value,d
	dc.w $fe3c,$c041|((\2)<<8),\1
	ENDM
V_SPLATL	MACRO								* data register number,d
	dc.w $fe00|(\1),$8041|((\2)<<8)
	ENDM
V_LOAD		MACRO								* n,d		move16 (An),Vd
	dc.w $0ed0|(\1),$5400|(((\2)&8)<<3)|((\2)&7)
	ENDM
V_LOADP		MACRO								* n,d		move16 (An)+,Vd
	dc.w $0ed8|(\1),$5400|(((\2)&8)<<3)|((\2)&7)
	ENDM
V_LOADM		MACRO								* n,d,d16	move16 d16(An),Vd
	dc.w $0ee8|(\1),$5400|(((\2)&8)<<3)|((\2)&7),(\3)&$ffff
	ENDM
V_STOREP	MACRO								* s,n		move16 Vs,(An)+		(s = 0-7)
	dc.w $0ec0|(\1),$5418|(\2)
	ENDM
V_STOREC	MACRO								* c,s,n		move16c Dc,Vs,(An)	(s = 0-7): the first Dc & 15 bytes
	dc.w $04c0|(\2),((\1)<<12)|$0410|(\3)
	ENDM

* V_ISZERO x,d: d = $ffff in every word where x = 0, else 0. Needs V13 = 8 x 1 and V15 = 0
V_ISZERO	MACRO
	V_SUBUSW \1,13,\2							* 1 where x = 0
	V_SUBW \2,15,\2								* 0 - 1 = $ffff
	ENDM

* BLIT_SETUP: d3 = width in pixels, d5/d6 (and d7 when \1 = 1) = pitches in pixels
* -> d3 = blocks of 8 pixels, d1 = bytes in the last, partial block, pitches in bytes
BLIT_SETUP	MACRO
	moveq #7,d1
	and.l d3,d1									* d1 = pixels in the last block (0 = none)
	lsr.w #3,d3									* d3 = blocks of 8 pixels
	add.l d5,d5									* pitches from pixels to bytes
	add.l d6,d6
	IFNE \1
	add.l d7,d7
	ENDC
	add.l d1,d1									* d1 = bytes in the last block
	beq.s .SetupDone\@
	add.l d1,d6									* the last block does not move a1
	add.l d1,d5									* it moves a0 (and a2) by 16 bytes instead of d1
	addiw.l #-16,d5
	IFNE \1
	add.l d1,d7
	addiw.l #-16,d7
	ENDC
.SetupDone\@:
	ENDM

* BLIT_ROWS: runs subroutine \1 for every block: it reads (a0)+, (a1) (and (a2)+ when \2 = 1)
* and gives 8 pixels in V6
BLIT_ROWS	MACRO
	bra.s .RowNext\@
.Row\@:
	move.w d3,d0								* d0 = block counter
	bra.s .BlockNext\@
.Block\@:
	bsr \1
	V_STOREP 6,1								* 8 pixels to (a1)+
.BlockNext\@:
	dbra d0,.Block\@
	tst.l d1
	beq.s .RowEnd\@
	bsr \1
	V_STOREC 1,6,1								* the last d1 bytes to (a1)
.RowEnd\@:
	add.l d5,a0
	add.l d6,a1
	IFNE \2
	add.l d7,a2
	ENDC
.RowNext\@:
	dbra d4,.Row\@
	ENDM

***************************************************
* ApolloFillBitMap                                *
***************************************************
* a0 = dst = destination pointer                  *
* d3 = w = blitbox width in Pixels                *
* d4 = h = blitbox height in Pixels               *
* d5 = d = blitbox colordepth in Bits             *
* d6 = dstmod = destination modulo in Pixels      *
* d7 = value in uint32_t (4 Bytes / 32 Bits)      *
***************************************************

	XDEF _ApolloFillBitMap
	CNOP 0,4

_ApolloFillBitMap:
	movem.l d6/d5/d4/d3,-(sp)			      		* Save registers to Stack
	lsr.l #3,d5											* d5 = convert colordepth in Bits to colordepth in Bytes
	mulu.l d5,d3										* d3 = calculate effective width in Bytes (width * colordepth)
	mulu.l d5,d6										* d6 = calculate effective destination modulo in Bytes (modulo * colordepth)
	V_SPLATL 7,0										* V0 = 4 x uint32_t value
	moveq #15,d1
	and.l d3,d1											* d1 = bytes after the last 16-byte block
	add.l d1,d6											* d6 = modulo including those bytes
	lsr.l #4,d3											* d3 = blocks of 16 bytes
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0										* d0 = block counter
	bra.s .GoLoopWidth16Byte

.LoopWidth16Byte:
	V_STOREP 0,0										* move16 v0,(a0)+

.GoLoopWidth16Byte:
	dbra.l d0,.LoopWidth16Byte
	V_STOREC 1,0,0										* move16c d1,v0,(a0): the last 0-15 bytes
	add.l d6,a0 										* a0 = next row

.EndLoopHeight:
	dbra.l d4,.LoopHeight                                 * d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6			    		* Restore all registers from Stack
	rts


***************************************************
* ApolloFillBlock                                 *
***************************************************
* a0 = dst = destination pointer                  *
* d3 = c = byte counter				              *
* d4 = value in uint32_t (4 Bytes / 32 Bits)      *
***************************************************

	XDEF _ApolloFillBlock
	CNOP 0,4

_ApolloFillBlock:
	move.l d3,d0
	lsr.l  #5,d0										* d0 = 32-Byte chunk counter
	V_SPLATL 4,0										* V0 = 4 x uint32_t value
	bra.s .EndLoop

.Loop32Byte:
	V_STOREP 0,0										* move16 v0,(a0)+
	V_STOREP 0,0										* move16 v0,(a0)+

.EndLoop:
	dbra.l d0,.Loop32Byte                              	* d0 = decrease loop counter and jump to .Loop32Byte
	rts


***************************************************
* ApolloFillColor                                 *
***************************************************
* a0 = dst = destination pointer                  *
* d3 = w = blitbox width in Pixels                *
* d4 = h = blitbox height in Pixels               *
* d5 = d = blitbox colordepth in Bits             *
* d6 = dstmod = destination modulo in Pixels      *
* d7 = color value (BYTE REVERSED !!!             *
***************************************************

	XDEF _ApolloFillColor
	CNOP 0,4

_ApolloFillColor:
	movem.l d7/d6/d5/d4/d3/d2,-(sp)			      		* Save registers to Stack
	lsr.l #3,d5											* d5 = convert colordepth in Bits to colordepth in Bytes
	mulu.l d5,d6										* d6 = calculate effective destination modulo in Bytes (modulo * colordepth)
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0										* d0 = reset width loop counter each height loop
	bra.s .GoLoopWidthColor	

.LoopWidthColor:
	move.l d5,d1
	move.l d7,d2	
	bra.s .GoLoopWidthColorByte							* d1 = reset color byte counter each width loop

.LoopWidthColorByte:
	move.b d2,(a0)+										* store Color Byte value into destination
	lsr.l #8,d2											* shift d2 right by 8 bits to get next color byte into lowest byte position	

.GoLoopWidthColorByte:
	dbra.l d1,.LoopWidthColorByte						* d1 = decrease color byte counter and jump to .GoLoopWidthColorByte

.GoLoopWidthColor:
	dbra.l d0,.LoopWidthColor							* d0 = decrease width loop counter and jump to .LoopWidthColor
	add.l d6,a0 										* a0 = add source pitch d5 to source pointer (modulo)

.EndLoopHeight:
	dbra.l d4,.LoopHeight                               * d0 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d2/d3/d4/d5/d6/d7			    		* Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyPicture                                         *
*************************************************************
* a0 = src = source pointer									*	
* a1 = dst = destination pointer							*
* d3 = w = blitbox width in Bytes                           *
* d4 = h = blitbox height in Bytes                          *
* d5 = srcmod = source modulo in Bytes						*
* d6 = dstmod = destination modulo in Bytes					*
*************************************************************

	XDEF _ApolloCopyPicture
	CNOP 0,4

_ApolloCopyPicture:
	movem.l a6/d6/d5/d4/d3,-(sp)	* Save all registers to Stack
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0					* d0 = reset width loop counter each height loop
	lsr.l  #4,d0					* divide width counter by 16 to convert byte pixel to 16-byte pixel chunk counter
	bra.s .GoLoopWidth16Byte

.LoopWidth16Byte:
	move16 (a0)+,(a1)+				* copy 16 bytes from a0 source to a1 destination
	
.GoLoopWidth16Byte:
	dbra.l   d0,.LoopWidth16Byte
	moveq #15,d0					* d0 = set lowest four bits to %1111 (= #15)
	and.l d3,d0						* d0 = mask lowest four bits of width for remainder byte pixel counter
	bra.s .GoLoopWidthByte			* Process remainder pixels

.LoopWidthByte:
	move.b (a0)+,(a1)+				* copy src-pixel to dst-pixel
.GoLoopWidthByte:
	dbra.l d0,.LoopWidthByte			* d0 = decrease byte pixel width loop counter and jump to .LoopWidthByte

.EndLoopWidth:
	add.l d5,a0						* a0 = add source pitch d4 to source pointer (modulo)
	add.l d6,a1						* a1 = add destination pitch d5 to destination pointer (modulo)

.EndLoopHeight:
	dbra.l d4,.LoopHeight				* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6/a6	* Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyPicture32 (32-Byte aligned width mandatory) 	*
*************************************************************
* a0 = s = source pointer									*	
* a1 = d = destination pointer								*
* d3 = w = blitbox width in Bytes							*
* d4 = h = blitbox height in Bytes							*
* d5 = smodulo = source modulo in Bytes						*
* d6 = dmodulo = destination pitch in Bytes					*
*************************************************************

	XDEF _ApolloCopyPicture32
	CNOP 0,4

_ApolloCopyPicture32:
	movem.l d6/d5/d4/d3,-(sp)		* Save all registers to Stack
    lsr.l  #5,d3					* divide width value by 32 to for 256-bit chunk counter
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0					* d0 = reset width loop counter each height loop
	bra.s .GoLoopWidth32Byte

.LoopWidth32Byte:
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	
.GoLoopWidth32Byte:
	dbra.l   d0,.LoopWidth32Byte

.EndLoopWidth:
	add.l d5,a0						* a0 = add source pitch d4 to source pointer (modulo)
	add.l d6,a1						* a1 = add destination pitch d5 to destination pointer (modulo)

.EndLoopHeight:
	dbra.l d4,.LoopHeight				* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6	    * Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyBlock                                           *
*************************************************************
* a0 = src = source pointer									*	
* a1 = dst = destination pointer							*
* d3 = size = block size in Bytes                           *
*************************************************************

	XDEF _ApolloCopyBlock
	CNOP 0,4

_ApolloCopyBlock:
	movem.l a6/d6/d5/d4/d3,-(sp)	* Save all registers to Stack

.LoopSize:
	move.l d3,d0					* d0 = set size loop counter
	lsr.l  #4,d0					* divide size counter by 16 to determine 16-byte chunk counter
	bra.s .GoLoopSize16Byte

.LoopSize16Byte:
	move16 (a0)+,(a1)+				* copy 16 bytes from a0 source to a1 destination
	
.GoLoopSize16Byte:
	dbra.l  d0,.LoopSize16Byte
	moveq #15,d0					* d0 = set lowest four bits to %1111 (= #15)
	and.l d3,d0						* d0 = mask lowest four bits of width for remainder byte counter
	bra.s .GoLoopSizeByte			* Process remainder bytes

.LoopSizeByte:
	move.b (a0)+,(a1)+				* copy src-byte to dst-byte

.GoLoopSizeByte:
	dbra.l d0,.LoopSizeByte			* d0 = decrease byte counter and jump to .LoopSizeByte

.EndLoopSize:
	movem.l (sp)+,d3/d4/d5/d6/a6	* Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyBlock32 (32-Byte aligned width mandatory) 	    *
*************************************************************
* a0 = s = source pointer									*	
* a1 = d = destination pointer								*
* d3 = w = block size in Bytes				     			*
*************************************************************

	XDEF _ApolloCopyBlock32
	CNOP 0,4

_ApolloCopyBlock32:
	movem.l d6/d5/d4/d3,-(sp)		* Save all registers to Stack

.LoopSize:
	move.l d3,d0					* d0 = reset width loop counter each height loop
    lsr.l  #5,d0					* divide size value by 32 to determine 256-bit chunk counter
	bra.s .GoLoopSize32Byte

.LoopSize32Byte:
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	
.GoLoopSize32Byte:
	dbra.l   d0,.LoopSize32Byte

.EndLoopSize:
	movem.l (sp)+,d3/d4/d5/d6	    * Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyLongs                                           *
*************************************************************
* a0 = src = source pointer									*	
* a1 = dst = destination pointer							*
* d3 = size = block size in Bytes                           *
*************************************************************

	XDEF _ApolloCopyLongs
	CNOP 0,4

_ApolloCopyLongs:
	movem.l a6/d6/d5/d4/d3,-(sp)	* Save all registers to Stack

.LoopSize:
	move.l d3,d0					* d0 = set size loop counter
	lsr.l  #2,d0					* divide size counter by 4 to determine 4-byte (LONG) chunk counter
	bra.s .GoLoopSize4Byte

.LoopSize4Byte:
	move.l (a0)+,(a1)+				* copy 4 bytes from a0 source to a1 destination
	
.GoLoopSize4Byte:
	dbra.l  d0,.LoopSize4Byte

.EndLoopSize:
	movem.l (sp)+,d3/d4/d5/d6/a6	* Restore all registers from Stack
	rts


*************************************************************
* ApolloCopyLongsToPort                                     *
*************************************************************
* a0 = src = source pointer                                 *
* a1 = port = data register, the same for every LONG        *
* d3 = size = block size in Bytes                           *
*************************************************************

	XDEF _ApolloCopyLongsToPort
	CNOP 0,4

_ApolloCopyLongsToPort:
	move.l d3,d0
	lsr.l  #2,d0					* d0 = number of LONGs
	bra.s  .GoLoopPort

.LoopPort:
	move.l (a0)+,(a1)				* the register steps its address by itself

.GoLoopPort:
	dbra.l d0,.LoopPort
	rts


*************************************************************
* ApolloFillLongs                                           *
*************************************************************
* a1 = dst = destination pointer							*
* d4 = value = fill value									*
* d3 = size = block size in Bytes                           *
*************************************************************

	XDEF _ApolloFillLongs
	CNOP 0,4

_ApolloFillLongs:
	movem.l a6/d6/d5/d4/d3,-(sp)	* Save all registers to Stack

.LoopSize:
	move.l d3,d0					* d0 = set size loop counter
	lsr.l  #2,d0					* divide size counter by 4 to determine 4-byte (LONG) chunk counter
	bra.s .GoLoopSize4Byte

.LoopSize4Byte:
	move.l d4,(a1)+					* fill 4 bytes at a1 with value in d4
	
.GoLoopSize4Byte:
	dbra.l  d0,.LoopSize4Byte

.EndLoopSize:
	movem.l (sp)+,d3/d4/d5/d6/a6	* Restore all registers from Stack
	rts

* Apollo CPU Tick *

	XDEF _ApolloCPUTick
	CNOP 0,4

_ApolloCPUTick:
	dc.w $4e7a,$0809			* Get current CPU cycle counter in d0
	rts


* Apollo CPU Delay *

	XDEF _ApolloCPUDelay
	CNOP 0,4

_ApolloCPUDelay:
	move.l d2,-(sp)				* Save d2
	move.w $dff3fc,d1			* VAMPIRE VERSION: low byte = CPU clock multiplier
	and.l #$ff,d1
	bne.s .HaveMultiplier
	moveq #14,d1				* No multiplier reported: assume x14 (99.31 MHz)
.HaveMultiplier:
	mulu.l #7094,d1				* Cycles per ms = multiplier x 7.09379 MHz / 1000
	mulu.l d1,d0				* d0 = cycles to wait (ms x cycles per ms)
	dc.w $4e7a,$2809			* movec CCC,d2: start cycle
.WaitLoop:
	dc.w $4e7a,$1809			* movec CCC,d1: current cycle
	sub.l d2,d1					* Cycles elapsed (correct across a 32-bit wrap)
	cmp.l d0,d1
	bcs.s .WaitLoop				* Loop while elapsed < cycles to wait
	move.l (sp)+,d2				* Restore d2
	rts


*********************************************************
* ApolloEndianSwapWordBuffer >=8Byte & 2Byte Aligned	*
*********************************************************
* a0 = s = buffer source pointer 						*
* d0 = l = buffer length	 							*
*********************************************************

	XDEF _ApolloEndianSwapWordBuffer
	CNOP 0,4

_ApolloEndianSwapWordBuffer:
	V_SPLATWI $00ff,1									* V1 = the second byte of every WORD
	moveq #14,d1
	and.l d0,d1											* d1 = bytes in the last block, whole WORDs only
	lsr.l #4,d0											* d0 = blocks of 16 bytes
	bra.s .Go16ByteLoop

.Loop16Byte:
	V_LOADM 0,0,1										* first byte of every WORD = the byte after it
	V_BSELM EA_A0D,1,0,-1								* second byte = the byte before it
	V_STOREP 0,0										* move16 v0,(a0)+

.Go16ByteLoop:
	dbra.l d0,.Loop16Byte
	V_LOADM 0,0,1
	V_BSELM EA_A0D,1,0,-1
	V_STOREC 1,0,0										* move16c d1,v0,(a0): the last 0-14 bytes
	rts


*********************************************************
* ApolloEndianSwapLongBuffer >=8Byte & 4Byte Aligned	*
*********************************************************
* a0 = s = buffer source pointer 						*
* d0 = l = buffer length	 							*
*********************************************************

	XDEF _ApolloEndianSwapLongBuffer
	CNOP 0,4

_ApolloEndianSwapLongBuffer:
	move.l #$00ff0000,d1
	V_SPLATL 1,1										* V1, V2, V3 = the 2nd, 3rd, 4th byte of every LONG
	lsr.l #8,d1
	V_SPLATL 1,2
	lsr.l #8,d1
	V_SPLATL 1,3
	moveq #12,d1
	and.l d0,d1											* d1 = bytes in the last block, whole LONGs only
	lsr.l #4,d0											* d0 = blocks of 16 bytes
	bra.s .Go16ByteLoop

.Loop16Byte:
	V_LOADM 0,0,3										* 1st byte of every LONG = its 4th
	V_BSELM EA_A0D,1,0,1								* 2nd byte = its 3rd
	V_BSELM EA_A0D,2,0,-1								* 3rd byte = its 2nd
	V_BSELM EA_A0D,3,0,-3								* 4th byte = its 1st
	V_STOREP 0,0										* move16 v0,(a0)+

.Go16ByteLoop:
	dbra.l d0,.Loop16Byte
	V_LOADM 0,0,3										* 1st byte of every LONG = its 4th
	V_BSELM EA_A0D,1,0,1								* 2nd byte = its 3rd
	V_BSELM EA_A0D,2,0,-1								* 3rd byte = its 2nd
	V_BSELM EA_A0D,3,0,-3								* 4th byte = its 1st
	V_STOREC 1,0,0										* move16c d1,v0,(a0): the last 0-12 bytes
	rts


* Apollo Endian Swap Word *

	XDEF _ApolloSwapWord
	CNOP 0,4

_ApolloSwapWord:
	perm #@0032,d0,d0									* swap WORD
	
	rts
	
* Apollo Endian Swap Long *

	XDEF _ApolloSwapLong
	CNOP 0,4

_ApolloSwapLong:
	perm #@3210,d0,d0									* swap LONG
	
	rts

* Apollo Endian Swap Octa *

	XDEF _ApolloSwapOcta
	CNOP 0,4

_ApolloSwapOcta:
	perm #@3210,d0,d0									* d0:d1 = the 64-bit value: reverse the bytes of both LONGs
	perm #@3210,d1,d1
	exg d0,d1											* and swap the LONGs

	rts


*********************************************************
* Apollo Blit with Transparency 						*
*********************************************************
* a0 = s = source pointer 								*
* a1 = d = destination pointer 							*
* d3 = w = blitbox width 								*
* d4 = h = blitbox height 								*
* d5 = spitch = source pitch in WORDS 					*
* d6 = dpitch = destination pitch in WORDS 				* 
*********************************************************

	XDEF _ApolloBlitLoop
	CNOP 0,4

_ApolloBlitLoop:
	movem.l d6/d5/d4/d3,-(sp)						* Save registers to Stack 
	BLIT_SETUP 0									* d3 = blocks of 8 pixels, d1 = bytes in the last block
	tst.l d1
	beq.s .EndLoopHeight
	addiw.l #16,d5									* here the last block does not move a0 either
	bra.s .EndLoopHeight

.LoopHeight:
	move.w d3,d0									* d0 = block counter
	bra.s .GoLoopWidth16Byte	

.LoopWidth16Byte:
	dc.w $0ed8,$d419								* move16.wm (a0)+,(a1)+: copy 8 pixels, $F81F is not written
.GoLoopWidth16Byte:
	dbra d0,.LoopWidth16Byte
	dc.w $0cd0,$1411								* move16.wm.count d1,(a0),(a1): the same for the last 0-14 bytes
	add.l d5,a0										* a0 = next source row
	add.l d6,a1										* a1 = next destination row

.EndLoopHeight:
	dbra d4,.LoopHeight								* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6						* Restore all registers from Stack
	rts


*************************************************************
* Apollo Copy 											 	*
*************************************************************
* a0 = s = source pointer									*	
* a1 = d = destination pointer								*
* d3 = w = blitbox width									*
* d4 = h = blitbox height									*
* d5 = spitch = source pitch in WORDS						*
* d6 = dpitch = destination pitch in WORDS					*
*************************************************************

	XDEF _ApolloCopyLoop
	CNOP 0,4

_ApolloCopyLoop:
	movem.l a6/d6/d5/d4/d3,-(sp)	* Save all registers to Stack
	lsl.l #1,d5						* convert spitch from pixel WORDS to BYTES
	lsl.l #1,d6						* convert dpitch from pixel WORDS to BYTES
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0					* d0 = reset width loop counter each height loop
	lsr.w  #3,d0					* divide width counter by 8 to convert 2-byte pixel to 16-byte pixel counter
	bra.s .GoLoopWidth16Byte

.LoopWidth16Byte:
	move16 (a0)+,(a1)+				* copy 16 bytes from a0 source to a1 destination
	
.GoLoopWidth16Byte:
	dbra   d0,.LoopWidth16Byte
	moveq #7,d0						* d0 = set lowest three bits to %111 (= #7)
	and.w d3,d0						* d0 = mask lowest three bits of width for remainder 2-byte pixel counter
	bra.s .GoLoopWidth2Byte			* Process remainder width WORD

.LoopWidth2Byte:
	move.w (a0)+,(a1)+				* copy src-pixel to dst-pixel
.GoLoopWidth2Byte:
	dbra d0,.LoopWidth2Byte			* d0 = decrease WORD width loop counter and jump to .Loop16bit

.EndLoopWidth:
	add.l d5,a0						* a0 = add source pitch d4 to source pointer (modulo)
	add.l d6,a1						* a1 = add destination pitch d5 to destination pointer (modulo)

.EndLoopHeight:
	dbra d4,.LoopHeight				* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6/a6	* Restore all registers from Stack
	rts


*************************************************************
* Apollo Copy (32-Byte aligned width mandatory) 			*
*************************************************************
* a0 = s = source pointer									*	
* a1 = d = destination pointer								*
* d3 = w = blitbox width									*
* d4 = h = blitbox height									*
* d5 = spitch = source pitch in WORDS						*
* d6 = dpitch = destination pitch in WORDS					*
*************************************************************

	XDEF _ApolloCopy32Loop
	CNOP 0,4

_ApolloCopy32Loop:
	movem.l d6/d5/d4/d3,-(sp)	* Save all registers to Stack
	lsl.l #1,d5						* convert spitch from pixel WORDS to BYTES
	lsl.l #1,d6						* convert dpitch from pixel WORDS to BYTES
    lsr.w  #4,d3					* divide width value by 16 to for 256-bit chunk counter
	bra.s .EndLoopHeight

.LoopHeight:
	move.l d3,d0					* d0 = reset width loop counter each height loop
	bra.s .GoLoopWidth32Byte

.LoopWidth32Byte:
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	move16 (a0)+,(a1)+				* copy 16 Bytes from a0 source to a1 destination
	
.GoLoopWidth32Byte:
	dbra   d0,.LoopWidth32Byte

.EndLoopWidth:
	add.l d5,a0						* a0 = add source pitch d4 to source pointer (modulo)
	add.l d6,a1						* a1 = add destination pitch d5 to destination pointer (modulo)

.EndLoopHeight:
	dbra d4,.LoopHeight				* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/d6	    * Restore all registers from Stack
	rts


*********************************************************
* Apollo Endian Swap (2-Byte)						 	*
*********************************************************
* a0 = s = buffer source pointer 						*
* d0 = l = buffer length	 							*
*********************************************************

	XDEF _ApolloEndianSwap2Loop
	CNOP 0,4

_ApolloEndianSwap2Loop:
	lsr.l #1,d0											* divide loopcounter by 2 for 2-Byte chunks
	bra.s .Go2ByteLoop

.Loop2Byte:
	move.w (a0),d1										* load WORD from a0
	perm #@0032,d1,d1									* swap BYTE pair
	move.w d1,(a0)+										* store WORD back in a0

.Go2ByteLoop:
	dbra.l d0,.Loop2Byte								* countdown loop for2-Byte chunks
	rts


*********************************************************
* Apollo Endian Swap (8-byte Chunks)				 	*
*********************************************************
* a0 = s = buffer source pointer 						*
* d0 = l = buffer length	 							*
*********************************************************

	XDEF _ApolloEndianSwap8Loop
	CNOP 0,4

_ApolloEndianSwap8Loop:
	bra.w _ApolloEndianSwapWordBuffer				* the same job, any number of WORDs


*********************************************************
* Apollo Uncompress Sprite incl. Endian & Color Swap    *
*********************************************************
* a0 = s = source pointer 								*
* a1 = d = destination pointer 							*
* d3 = w = sprite width 								*
* d4 = h = sprite height 								*
* d5 = spitch = source pitch in BYTES 					*
* $f81f = transparency color to replace $07C0 (green)	* 
*********************************************************

	XDEF _ApolloUncompressLoop
	CNOP 0,4

_ApolloUncompressLoop:
	movem.l d6/d5/d4/d3/d2,-(sp)					    * Save registers to Stack 
	bra.s .GoLoopHeight

.LoopHeight:
	move.l d3,d0									* d0 = reset width loop counter each height loop
	move.w (a0)+,d1									* d1 = read first WORD value from row (= number of lead transparency pixels)
	move.w (a0)+,d2									* d2 = read second WORD value from row (= number of lead transparency + sprite pixels -1)

.StartLoopWidth

.LeadPixels:
	cmp.w #$ffff,d1									* check if we have leading transparency pixels (0xffff = no)
	beq.s .SpritePixels								* if we don't then skip to GoPixels, if we do proceeed to GoLeadPixels
	sub.w d1,d0										* decrease width loop counter with amount of leading transparency pixels
	move.w d1,d6									* d6 = copy from d1 (= number of lead transparency pixels) 
	bra.s .GoLoopLeadPixels
.LoopLeadPixels:
	move.w #$f81f,(a1)+								* set destination pixel to transparent 
.GoLoopLeadPixels:
	dbra d1,.LoopLeadPixels							* decrease lead transparency pixel counter and if zero proceed to .GoPixels

.SpritePixels:
	cmp.w #$ffff,d2									* check if we have sprite pixels (0xffff = no)
	beq.s .TrailPixels								* if we don't then skip to GoTrailPixels, if we do proceeed to GoPixels
	addq.w #1,d2									* increase d2 with 1 (= number of lead transparency + sprite pixels)
	sub.w d6,d2										* substract the lead transparency to get the correct amount of sprite pixels
	sub.w d2,d0										* decrease width loop counter with amount of sprite pixels	
	bra.s .GoLoopSpritePixels

.LoopSpritePixels:
	move.w (a0)+,d1
	cmp.w #$07c0,d1
	beq.s .BlitTransparent
	move.w d1,(a1)+									* copy src-pixel to dest-pixel
	bra.s .GoLoopSpritePixels

.BlitTransparent:
	move.w #$f81f,(a1)+									* copy shadow color pixel to dest-pixel

.GoLoopSpritePixels:
	dbra d2,.LoopSpritePixels						* decrease lead transparency pixel counter and if zero proceed to .GoPixels

.TrailPixels:
	bra.s .GoLoopTrailPixels
.LoopTrailPixels:
	move.w #$f81f,(a1)+								* set destination pixel to transparent - change back to #$f81f
.GoLoopTrailPixels:
	dbra d0,.LoopTrailPixels						* decrease (remaining) width counter and if zero proceed

.EndLoopWidth:
	add.l d5,a1										* a1 = add pitch d5 to destination pointer (modulo)

.GoLoopHeight:
	dbra d4,.LoopHeight								* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d2/d3/d4/d5/d6   					* Restore all registers from Stack
	rts


*********************************************************
* Apollo Uncompress Vector Sprite		 				*
*********************************************************
* a0 = s = source pointer to base of dictionary			*
* a1 = s = index pointer for offset from base 			*
* a2 = d = destination pointer 							*
* d3 = w = sprite width 								*
* d4 = h = sprite height 								*
* d5 = spitch = source pitch in BYTES 					*
*********************************************************

	XDEF _ApolloUncompressVectorLoop
	CNOP 0,4

_ApolloUncompressVectorLoop:
	movem.l a2/a3/d5/d4/d3,-(sp)					* Save registers to Stack 
	lsl.l #1,d5										* convert spitch from pixel WORDS to BYTES
	lsr.l #2,d3										* d3 = width counter = Sprite Width / 4 (4xWORD chunks) 
	bra.s .GoLoopHeight

.LoopHeight:
	move.l d3,d0									* d0 = reset width loop counter each height loop

.LoopWidth:
	bra.s .GoLoopWidth
.LoopChunks:
	move.l a0,a3									* a3 = copy of base pointer to sprite dictionary
	move.w (a1)+,d1									* d1 = read index value (offset) in UOCTA (8BYTE) from (a1)
	lsl.w #3,d1										* recalculate index to BYTE = x8 = shift-left 3 positions
	add.w d1,a3										* add index to copy of base address of sprite dictionary
	move.l (a3)+,(a2)+								* copy 8BYTES from the index location to destination
	move.l (a3),(a2)+
.GoLoopWidth:
	dbra d0,.LoopChunks								* decrease width counter and if zero proceed to .EndLoopWidth
.EndLoopWidth:
	add.l d5,a2										* a1 = add pitch d5 to destination pointer (modulo)

.GoLoopHeight:
	dbra d4,.LoopHeight								* d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5/a2/a3					* Restore all registers from Stack
	rts

*************************************************************
* Apollo Take Over										 	*
*************************************************************

	XDEF _ApolloTakeOver
	XREF _LVOOpenLibrary
	XREF _LVOCloseWorkBench
	XREF _LVOFindTask
	XREF _LVOSetTaskPri

	INCLUDE "exec/types.i"
	INCLUDE "dos/dos.i"
	INCLUDE "lvo/intuition_lib.i"
	INCLUDE "intuition/intuition.i"
	INCLUDE "intuition/intuitionbase.i"

	CNOP 0,4

_ApolloTakeOver:

	movem.l a6,-(sp)				* Save all registers to Stack

	movea.l $4.w,a6					* Load Exec base address in a6

	lea INTName(pc),a1 				* a1 = intuition.library name
	moveq #0,d0						* d0 = intuition library version (0 = whatever)							
  	jsr _LVOOpenLibrary(a6)        	* open intuition library
	move.l d0,ApolloIntBase			* remember it for ApolloRelease
	beq.s .NoIntuition				* intuition.library not opened: leave the Workbench alone

	movea.l d0,a6
  	jsr _LVOCloseWorkBench(a6)     	* close workbench
.NoIntuition:

	movea.l $4.w,a6					* Load Exec base address in a6

	clr.l a1            			* Store 0 in a1 (current task)
	jsr _LVOFindTask(a6)			* Find current task ID (return in d0)
	move.l d0,a1					* Store Task ID in a1
    moveq #20,d0		 			* Store Task Prio in d0
    jsr _LVOSetTaskPri(a6)
	move.l d0,ApolloOldPri			* remember the old priority for ApolloRelease

	movem.l (sp)+,a6				* Save all registers to Stack

  	rts

INTName dc.b    'intuition.library',0
	CNOP 0,4
ApolloIntBase	dc.l 0				* intuition.library base opened by ApolloTakeOver
ApolloOldPri	dc.l 0				* task priority before ApolloTakeOver

*************************************************************
* Apollo Release: undoes ApolloTakeOver						*
*************************************************************

	XDEF _ApolloRelease
	XREF _LVOCloseLibrary
	CNOP 0,4

_ApolloRelease:
	movem.l a6,-(sp)				* Save a6
	movea.l $4.w,a6					* Exec base
	suba.l a1,a1					* a1 = 0: current task
	jsr _LVOFindTask(a6)
	movea.l d0,a1
	move.l ApolloOldPri(pc),d0		* old priority
	jsr _LVOSetTaskPri(a6)
	move.l ApolloIntBase(pc),d0
	beq.s .NoIntuition				* ApolloTakeOver did not open intuition.library
	movea.l d0,a6
	jsr _LVOOpenWorkBench(a6)		* reopen the Workbench
	movea.l a6,a1
	movea.l $4.w,a6
	jsr _LVOCloseLibrary(a6)		* close the intuition.library ApolloTakeOver opened
	clr.l ApolloIntBase
.NoIntuition:
	movem.l (sp)+,a6				* Restore a6
	rts


*************************************************************
* Apollo Forbid 										 	*
*************************************************************

	XDEF _ApolloForbid
	XREF _LVOForbid

	INCLUDE "exec/types.i"

	CNOP 0,4

_ApolloForbid:

	movem.l a6,-(sp)				* Save all registers to Stack

	movea.l $4.w,a6					* Load Exec base address in a6
	jsr _LVOForbid(a6)	    		* Forbid()
    
	movem.l (sp)+,a6				* Save all registers to Stack

  	rts

*************************************************************
* Apollo Permit: undoes ApolloForbid						*
*************************************************************

	XDEF _ApolloPermit
	XREF _LVOPermit
	CNOP 0,4

_ApolloPermit:
	movem.l a6,-(sp)
	movea.l $4.w,a6
	jsr _LVOPermit(a6)				* Permit()
	movem.l (sp)+,a6
	rts


*************************************************************
* Apollo Disable										 	*
*************************************************************

	XDEF _ApolloDisable
    XREF _LVODisable

	INCLUDE "exec/types.i"

	CNOP 0,4

_ApolloDisable:

	movem.l a6,-(sp)				* Save all registers to Stack

    ; --- To Disable Everything ---
    movea.l 4.w,a6      ; ExecBase
    jsr _LVODisable(a6) ; Call Disable()

	movem.l (sp)+,a6				* Save all registers to Stack

    rts

*************************************************************
* Apollo Enable: undoes ApolloDisable						*
*************************************************************

	XDEF _ApolloEnable
	XREF _LVOEnable
	CNOP 0,4

_ApolloEnable:
	movem.l a6,-(sp)
	movea.l $4.w,a6
	jsr _LVOEnable(a6)				* Enable()
	movem.l (sp)+,a6
	rts



********************************************
* Apollo Timer                             *
********************************************

    XDEF _ApolloTimer               * Export ApolloTimer() function to C++
    XDEF _GlobalTimer               * Export GlobalTimer variable to C++
    XREF _LVOAddIntServer           * Reference to Include

    CNOP 0,4

_ApolloTimer:
	movem.l a6,-(sp)	            * Save registers to Stack 
    movea.l $4.w,a6                 * a6 = Exec Base
    moveq.l #5,d0                   * d0 = VBL Interrupt Number
    lea ApolloTimerServer(pc),a1    * a1 = ApolloTimerServer
    jsr _LVOAddIntServer(a6)        * call AddIntServer(d0, a1)
    movem.l (sp)+,a6   	            * Restore all registers from Stack
    rts

* ApolloTimerStop: removes the server again. Call it before the program exits:
* the server node lives in this program's memory.
    XDEF _ApolloTimerStop
    XREF _LVORemIntServer
    CNOP 0,4
_ApolloTimerStop:
	movem.l a6,-(sp)
    movea.l $4.w,a6                 * a6 = Exec Base
    moveq.l #5,d0                   * d0 = VBL Interrupt Number
    lea ApolloTimerServer(pc),a1    * a1 = ApolloTimerServer
    jsr _LVORemIntServer(a6)        * call RemIntServer(d0, a1)
    movem.l (sp)+,a6
    rts

ApolloTimerServer:                  * Struct Interrupt {Struct Node _Node,
    dc.l    0,0                     * Struct Node {Struct Node _Succ = 0, Struct Node _Pred = 0
    dc.b    2,0                     * UBYTE _Type = 2, BYTE _Prio = 0
    dc.l    IntName                 * char *_Name }
    dc.l    0,ApolloTimerCode       * APTR _Data = 0, void (*_Code)() = ApolloTimerIRQ }

ApolloTimerCode:
    addq.l #1,_GlobalTimer          * Increase GlobalTimer Counter each VBL
    moveq #0,d0                     * Z-Flag (latest code in chain)
	rts

IntName:        dc.b    "ApolloTimerIRQ",0

_GlobalTimer    dc.l    0


***************************************************
* Apollo Fill                                     *
***************************************************
* a0 = d = destination pointer                    *
* d3 = w = blitbox width                          *
* d4 = h = blitbox height                         *
* d5 = dpitch = destination pitch in BYTES        *
* d7 = fill color (R5G6B5)                        *
***************************************************

	XDEF _ApolloFillLoop
	CNOP 0,4

_ApolloFillLoop:
	movem.l d5/d4/d3,-(sp)				      			* Save registers to Stack
	add.l d5,d5											* d5 = convert dpitch from pixel WORDS to BYTES
	V_SPLATW 7,0										* V0 = 8 x WORD fill color
	moveq #7,d1
	and.l d3,d1
	add.l d1,d1											* d1 = bytes after the last block of 8 pixels
	add.l d1,d5											* d5 = pitch including those bytes
	lsr.w #3,d3											* d3 = blocks of 8 pixels
	bra.s .EndLoopHeight

.LoopHeight:
	move.w d3,d0										* d0 = block counter
	bra.s .GoLoopWidth16Byte	

.LoopWidth16Byte:
	V_STOREP 0,0										* move16 v0,(a0)+

.GoLoopWidth16Byte:
	dbra d0,.LoopWidth16Byte
	V_STOREC 1,0,0										* move16c d1,v0,(a0): the last 0-14 bytes
	add.l d5,a0 										* a0 = next row

.EndLoopHeight:
	dbra d4,.LoopHeight                                 * d4 = decrease height loop counter and jump to .LoopHeight
	movem.l (sp)+,d3/d4/d5				    			* Restore all registers from Stack
	rts


*********************************************************
* Alpha map blits: shared code							*
*********************************************************
* For every pixel, with A = the alpha level from the	*
* map: dst = (src * A >> 8) + (dst * (255 - A) >> 8)	*
* A source pixel $F81F is transparent.					*
* The alpha level is ((map pixel * d0) & d1) >> 8.		*
*********************************************************

* Constants: V8 = $ff00, V11 = d1, V12 = d0, V13 = 1, V14 = $f81f, V15 = 0
	CNOP 0,4
AlphaMapSetup:
	V_SPLATW 0,12
	V_SPLATW 1,11
	V_SPLATWI $ff00,8
	V_SPLATWI 1,13
	V_SPLATWI $f81f,14
	V_SPLATWI 0,15
	rts

* In: a0 = src, a1 = dst, a2 = alpha map. Out: V6 = 8 pixels, V0 = src, V1 = dst. a0 and a2 + 16
	CNOP 0,4
AlphaMapBlock:
	V_LOADP 2,2											* V2 = map pixels p0-p7
	V_MERGELM EA_A2D,2,2,-8								* with p4-p7 merged in: p0 p1 p4 p5 p2 p3 p6 p7,
														* the order in which UNPACKPIX gives the colors
	V_MULLW 12,2,2
	V_AND 11,2,2										* V2 = A << 8
	V_EOR 8,2,3											* V3 = (255 - A) << 8
	V_MERGEW 15,2,4										* V4:V5 = A << 24
	V_MERGEW 15,3,6										* V6:V7 = (255 - A) << 24
	V_LOADP 0,0											* V0 = src pixels
	V_UNPACKPIX 0,2
	V_MULA 4,2,2										* V2:V3 = src * A >> 8
	V_MULA 5,3,3
	V_OR 6,2,2											* with 255 - A in the alpha byte
	V_OR 7,3,3
	V_LOAD 1,1											* V1 = dst pixels
	V_UNPACKPIX 1,4
	V_MULA 2,4,4										* V4:V5 = src part + (dst * (255 - A) >> 8)
	V_MULA 3,5,5
	V_PACKPIX 6,5,4										* V6 = the result in R5G6B5
	V_EOR 14,0,7
	V_ISZERO 7,7
	V_BSEL 1,7,6										* transparent source pixel: keep dst
	rts


*********************************************************
* Apollo Blit Blue Alpha to UI                          *
*                                                       *
* Destination = Trans ($f81f) -> Blit when Alpha > $c0  *
* Destination = Color         -> Perform Alpha Blit     *
*                                                       *
* UI = PiP = Cookie-Cut on Background (Trans = $f81f)   *
* So Alpha Blit is not possible on Transparent Surface  *  
*********************************************************
* a0 = src = source pointer                             *
* a1 = dst = destination pointer                        *
* a2 = alpha = alpha pointer                            *
* d3 = width = blitbox width                            *
* d4 = height = blitbox height                          *
* d5 = spitch = source pitch in BYTES                   *
* d6 = dpitch = destination pitch in BYTES              * 
* d7 = apitch = alpha pitch in BYTES                    * 
*********************************************************

	XDEF _ApolloBlitBlueAlphaUILoop
	CNOP 0,4

_ApolloBlitBlueAlphaUILoop:
	movem.l a2/d7/d6/d5/d4/d3,-(sp)					* Save all registers to Stack
	moveq #1,d0											* alpha = RED of the map, upper 5 bits
	move.l #$f800,d1
	bsr AlphaMapSetup
	V_SPLATWI $001f,9									* V9 = BLUE of a pixel
	V_SPLATWI 24,10										* V10 = $c0 in 5 bits
	BLIT_SETUP 1
	BLIT_ROWS .Block,1
	movem.l (sp)+,d3/d4/d5/d6/d7/a2		    			* Restore all registers from Stack
	rts

.Block:
	bsr AlphaMapBlock									* V6 = alpha blit, V0 = src, V1 = dst
	V_LOADM 2,3,-16										* V3 = map pixels
	V_AND 9,3,3											* V3 = BLUE of the map
	V_SUBUSW 10,3,3										* V3 = 0 where BLUE (as 8 bits) <= $c0
	V_ISZERO 3,3
	V_BSEL 1,3,0										* V0 = src where BLUE > $c0, else dst
	V_EOR 14,1,2
	V_ISZERO 2,2
	V_BSEL 0,2,6										* destination pixel $F81F: take V0
	rts


*********************************************************
* Apollo Blit Red Alpha to Background                   *
*********************************************************
* a0 = src = source pointer                             *
* a1 = dst = destination pointer                        *
* a2 = alpha = alpha pointer                            *
* d3 = width = blitbox width                            *
* d4 = height = blitbox height                          *
* d5 = spitch = source pitch in BYTES                   *
* d6 = dpitch = destination pitch in BYTES              * 
* d7 = apitch = alpha pitch in BYTES                    * 
*********************************************************

	XDEF _ApolloBlitRedAlphaBGLoop
	CNOP 0,4

_ApolloBlitRedAlphaBGLoop:
	moveq #1,d0										* alpha = upper byte of the map pixel (RED)
	move.l #$ff00,d1

AlphaMapBlit:
	movem.l a2/d7/d6/d5/d4/d3,-(sp)					* Save all registers to Stack
	bsr AlphaMapSetup
	BLIT_SETUP 1
	BLIT_ROWS AlphaMapBlock,1
	movem.l (sp)+,d3/d4/d5/d6/d7/a2		    			* Restore all registers from Stack
	rts


*********************************************************
* Apollo Blit Green Alpha to Background                 *
*********************************************************
* a0 = src = source pointer                             *
* a1 = dst = destination pointer                        *
* a2 = alpha = alpha pointer                            *
* d3 = width = blitbox width                            *
* d4 = height = blitbox height                          *
* d5 = spitch = source pitch in BYTES                   *
* d6 = dpitch = destination pitch in BYTES              * 
* d7 = apitch = alpha pitch in BYTES                    * 
*********************************************************

	XDEF _ApolloBlitGreenAlphaBGLoop
	CNOP 0,4

_ApolloBlitGreenAlphaBGLoop:
	moveq #16,d0										* alpha = bits 11-4 of the map pixel (GREEN)
	move.l #$ff00,d1
	bra.s AlphaMapBlit


*********************************************************
* Apollo Blit Blue Alpha to Background                  *
*********************************************************
* a0 = src = source pointer                             *
* a1 = dst = destination pointer                        *
* a2 = alpha = alpha pointer                            *
* d3 = width = blitbox width                            *
* d4 = height = blitbox height                          *
* d5 = spitch = source pitch in BYTES                   *
* d6 = dpitch = destination pitch in BYTES              * 
* d7 = apitch = alpha pitch in BYTES                    * 
*********************************************************

	XDEF _ApolloBlitBlueAlphaBGLoop
	CNOP 0,4

_ApolloBlitBlueAlphaBGLoop:
	moviw.l #2048,d0									* alpha = BLUE of the map pixel, 5 bits
	move.l #$f800,d1
	bra.s AlphaMapBlit


*********************************************************
* Apollo Blit Alpha with Transparency 					*
*********************************************************
* a0 = s = source pointer 								*
* a1 = d = destination pointer 							*
* d3 = w = blitbox width 								*
* d4 = h = blitbox height 								*
* d5 = spitch = source pitch in BYTES			 		*
* d6 = dpitch = destination pitch in BYTES 				* 
* d7 = al = constant alpha level (0-255) 0=transparent 	*
*********************************************************

	XDEF _ApolloBlitAlphaConstLoop
	CNOP 0,4

_ApolloBlitAlphaConstLoop:
	movem.l d7/d6/d5/d4/d3,-(sp)				      	* Save registers to Stack
	ror.l #8,d7
	andi.l #$ff000000,d7								* d7 = alpha-level A << 24
	V_SPLATL 7,12										* V12 = A << 24
	eori.l #$ff000000,d7
	V_SPLATL 7,11										* V11 = (255 - A) << 24
	V_SPLATWI 1,13
	V_SPLATWI $f81f,14
	V_SPLATWI 0,15
	BLIT_SETUP 0
	BLIT_ROWS .Block,0
	movem.l (sp)+,d3/d4/d5/d6/d7			    		* Restore all registers from Stack
	rts

.Block:
	V_LOADP 0,0											* V0 = src pixels
	V_UNPACKPIX 0,2
	V_MULA 12,2,2										* V2:V3 = src * A >> 8
	V_MULA 12,3,3
	V_OR 11,2,2											* with 255 - A in the alpha byte
	V_OR 11,3,3
	V_LOAD 1,1											* V1 = dst pixels
	V_UNPACKPIX 1,4
	V_MULA 2,4,4										* V4:V5 = src part + (dst * (255 - A) >> 8)
	V_MULA 3,5,5
	V_PACKPIX 6,5,4										* V6 = the result in R5G6B5
	V_EOR 14,0,7
	V_ISZERO 7,7
	V_BSEL 1,7,6										* transparent source pixel: keep dst
	rts


*********************************************************
* Apollo Blit Alpha with Color Key and Transparency 	*
*********************************************************
* a0 = s = source pointer 								*
* a1 = d = destination pointer 							*
* d3 = w = blitbox width 								*
* d4 = h = blitbox height 								*
* d5 = spitch = source pitch in BYTES 					*
* d6 = dpitch = destination pitch in BYTES 				* 
* d7 = al = alpha level (0-255) 						*
* a2 = ac = alpha color (R5G6B5)			 			*
*********************************************************

	XDEF _ApolloBlitAlphaKeyTransLoop
	CNOP 0,4

_ApolloBlitAlphaKeyTransLoop:
	movem.l d7/d6/d5/d4/d3,-(sp)				      	* Save registers to Stack
	ror.l #8,d7
	andi.l #$ff000000,d7								* d7 = alpha-level A << 24
	V_SPLATL 7,12										* V12 = A << 24
	move.l a2,d0
	V_SPLATW 0,11										* V11 = the alpha color
	V_SPLATWI 1,13
	V_SPLATWI $f81f,14
	V_SPLATWI 0,15
	BLIT_SETUP 0
	BLIT_ROWS .Block,0
	movem.l (sp)+,d3/d4/d5/d6/d7			    		* Restore all registers from Stack
	rts

.Block:
	V_LOADP 0,6											* V6 = src pixels
	V_LOAD 1,1											* V1 = dst pixels
	V_UNPACKPIX 1,4
	V_MULA 12,4,4
	V_MULA 12,5,5
	V_PACKPIX 2,5,4										* V2 = dst * A >> 8
	V_EOR 11,6,3
	V_EOR 14,6,7
	V_ISZERO 3,3										* V3 = source is the alpha color
	V_ISZERO 7,7										* V7 = source is transparent
	V_BSEL 1,7,6										* transparent: keep dst
	V_BSEL 2,3,6										* alpha color: the darkened dst
	rts


*********************************************************
* Apollo Blit Alpha Horizontal Line                     *
*********************************************************
* a0 = s = source pointer 								*
* a1 = d = destination pointer 							*
* d3 = w = line width 									*
* d6 = sc = source color to be added (R8G8B8 24-bit)	* 
* d7 = al = alpha level to be multiplied (0-255) 		*
*********************************************************

	XDEF _ApolloBlitAlphaHorizontalLineLoop
	CNOP 0,4

_ApolloBlitAlphaHorizontalLineLoop:
	movem.l d7/d3,-(sp)							      	* Save registers to Stack
	ror.l #8,d7
	andi.l #$ff000000,d7								* d7 = alpha-level A << 24
	V_SPLATL 7,12										* V12 = A << 24
	V_SPLATL 6,11										* V11 = the color to be added
	moveq #7,d1
	and.l d3,d1
	add.l d1,d1											* d1 = bytes after the last block of 8 pixels
	lsr.w #3,d3											* d3 = blocks of 8 pixels
	bra.s .GoLoopWidth16Byte

.LoopWidth16Byte:
	bsr.s .Block
	V_STOREP 6,1										* 8 pixels to (a1)+
.GoLoopWidth16Byte:
	dbra d3,.LoopWidth16Byte
	bsr.s .Block
	V_STOREC 1,6,1										* the last 0-14 bytes
	movem.l (sp)+,d3/d7						    		* Restore all registers from Stack
	rts

.Block:
	V_LOADP 0,0											* V0 = src pixels
	V_UNPACKPIX 0,2
	V_MULA 12,2,2										* V2:V3 = src * A >> 8
	V_MULA 12,3,3
	V_ADDUSB 11,2,2										* + color, stops at 255
	V_ADDUSB 11,3,3
	V_PACKPIX 6,3,2
	rts


*********************************************************
* ApolloGetMouseDelta                                   *
*********************************************************
* a0 = Mouse_Old-X [15-8] | Mouse_Old-Y [7-0]           *
*********************************************************

    XDEF _ApolloGetMouseDelta
    CNOP 0,4

_ApolloGetMouseDelta:
    lea.l $dff00a,a1        ; a1 = [15-8] Mouse Y | [7-0] Mouse X

.GetMouseDeltaX:
    clr.l d0
    clr.l d1
    move.b 1(a1),d0         ; d0 = current mouse X in lower byte
    move.b 1(a0),d1         ; d1 = old mouse X in lower byte
    move.b d0,1(a0)         ; store Delta in a0 (Mouse_Old)
    sub.w d1,d0             ; d0 = Delta X

.CheckUnderFlowX:
    cmp.w   #-127,d0
    bge     .CheckOverFlowX
    add.w   #255,d0            ; d0 = Delta X + 255

.CheckOverFlowX:
    cmp.w   #127,d0
    ble     .ShiftDeltaX
    sub.w   #255,d0            ; d0 = Delta X - 255

.ShiftDeltaX:
    lsl.l #8,d0              ; d0 = Delta X in upper WORD
    lsl.l #8,d0              ; d0 = Delta X in upper WORD
    
.GetMouseDeltaY:
    clr.l d1
    move.b 0(a1),d0         ; d0 = current mouse Y in lower byte
    move.b 0(a0),d1         ; d1 = old mouse Y in lower byte
    move.b d0,0(a0)         ; store Delta in a0 (Mouse_Old)
    sub.w d1,d0             ; d0 = Delta Y in lower WORD

.CheckUnderFlowY:
    cmp.w   #-127,d0
    bge     .CheckOverFlowY
    add.w   #255,d0            ; d0 = Delta Y + 255

.CheckOverFlowY:
    cmp.w   #127,d0
    ble     .ReadMouse
    sub.w   #255,d0            ; d0 = Delta Y - 255

.ReadMouse:
    move.l $dfe1d0,d1         ; d1 = read current mouse X from CIA-A
    add.l d0,d1                 ; d1 = new mouse X

.CheckBorderTop:
    cmp.w #0,d1
    bge     .CheckBorderBottom
    move.w #0,d1            ; d1 = 0

.CheckBorderBottom:
    cmp.w #480,d1
    ble     .WriteMouse
    move.w #480,d1            ; d1 = 480

.WriteMouse:
    move.l d1,$dff1d0          ; write new mouse X to CIA-A

.Exit:
    rts
