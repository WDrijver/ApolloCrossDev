*********************************************************
* Apollo Endian Swap: swaps the two bytes of every WORD	*
* 16 bytes at a time in V0, with the 68080's 128-bit	*
* instructions. Reads 1 byte before and after the buffer.*
*********************************************************
* a0 = s = buffer source pointer 						*
* d0 = l = buffer length in bytes						*
*********************************************************

	XDEF _ApolloEndianSwap8
	CNOP 0,4

_ApolloEndianSwap8:
	splatw #$00ff,v1									* v1 = mask: the second byte of every WORD
	moveq #14,d1
	and.l d0,d1											* d1 = bytes in the last block, whole WORDs only
	lsr.l #4,d0											* d0 = loopcounter: blocks of 16 bytes
	bra.s .Go16ByteLoop

.Loop16Byte:
	vmove16 (1,a0),v0									* first byte of every WORD = the byte after it
	bsel (-1,a0),v1,v0									* second byte = the byte before it
	vmove16 v0,(a0)+									* store 8 x WORD

.Go16ByteLoop:
	dbra.l d0,.Loop16Byte								* countdown loop for blocks of 16 bytes
	vmove16 (1,a0),v0
	bsel (-1,a0),v1,v0
	vmove16c d1,v0,(a0)									* store the last 0-14 bytes
	rts
