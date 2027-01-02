| ULONG abicall(void *fn): D8-D31 and FP8-FP31 get a pattern, then fn(), then they go to _abi_after
	.text
	.globl _abicall
_abicall:
	move.l 4(%sp),%a0
	movem.l %d2-%d7/%a2-%a6,-(%sp)
	datastm %d8,#24,-(%sp)
	fstorem.d %fp8,#24,-(%sp)
	lea _abi_before,%a1
	dataldm (%a1)+,%d8,#24
	floadm.d (%a1)+,%fp8,#24
	jsr (%a0)
	lea _abi_after,%a1
	datastm %d8,#24,(%a1)+
	fstorem.d %fp8,#24,(%a1)+
	floadm.d (%sp)+,%fp8,#24
	dataldm (%sp)+,%d8,#24
	movem.l (%sp)+,%d2-%d7/%a2-%a6
	rts
	.comm _abi_before,288
	.comm _abi_after,288
