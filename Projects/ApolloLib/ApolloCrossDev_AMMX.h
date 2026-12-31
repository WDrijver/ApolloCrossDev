/* 128-bit AMMX of the 68080 in C, for ApolloCrossDev GCC and Apollo V4 with core 12969 or newer.
 *
 * GCC does not know V0-V31, so YOU choose them: a V register is a constant number, 0 to 31.
 * They are scratch: every function call may change them, also one the compiler adds. So load,
 * calculate and store between two calls, and never expect a value from another function.
 * The operating system must save them at a task switch, as ApolloOS R10 does.
 *
 * The first operand (a) can come from memory without a load of its own:
 *   V_ADDB(a,b,d)          register
 *   V_ADDB_M(p,b,d)        16 bytes at p
 *   V_ADDB_P(p,b,d)        the same, then p moves on 16 bytes (p must be a pointer variable)
 *   V_ADDB_O(p,o,b,d)      16 bytes at o bytes after p, o a constant from -32768 to 32767
 * Any address is allowed, aligned or not. The result is always in d; a and b stay as they are.
 *
 * Example, brighter pixels, 16 bytes at a time:
 *   V_SPLATB(16,1);
 *   for (n = bytes / 16; n; n--) { V_ADDUSB_P(src,1,0); V_STORE_P(0,dst); }
 *
 * No macros for the compares, minimum and maximum of the decoder sheet: cores 13067 and 13074 do
 * not decode them. $29-$2F and $32-$37 all give b OR a there, and $28, $30 and $31 are V_AVGB and the
 * shifts by 1. V_MINUB and V_MAXUB below do it with two instructions.
 */
#ifndef APOLLOCROSSDEV_AMMX_H
#define APOLLOCROSSDEV_AMMX_H

#if !defined(__mc68080__) && !defined(__mc68080) && !defined(mc68080)
#error "ApolloCrossDev_AMMX.h needs -m68080"
#endif

/* The code words. gas has no names for these instructions, and the number of the address or data
   register is only known after register allocation, so .irp looks for it. */
#define V__1(a,b,d)     "0xfe00+(" #a ")/16*256+(" #b ")/16*128+(" #d ")/16*64+"
#define V__2(op,b,d)    "+(" #b ")%%16*4096+(" #d ")%%16*256+0x40+" #op
#define V__AN(w1,w2,r)  "\t.set .Lvn,0\n\t.irp r,a0,a1,a2,a3,a4,a5,a6,sp\n\t.ifc \\r," r "\n\t.short " w1 ".Lvn," w2 "\n\t.endif\n\t.set .Lvn,.Lvn+1\n\t.endr"
#define V__DN(w1,w2,r)  "\t.set .Lvn,0\n\t.irp r,d0,d1,d2,d3,d4,d5,d6,d7\n\t.ifc \\r," r "\n\t.short " w1 ".Lvn," w2 "\n\t.endif\n\t.set .Lvn,.Lvn+1\n\t.endr"

#define V_OP(op,a,b,d)     __asm__ volatile ("\t.short " V__1(a,b,d) "(" #a ")%%16,0" V__2(op,b,d) : : : "memory")
#define V_OP_M(op,p,b,d)   __asm__ volatile (V__AN(V__1(0,b,d) "0x10+","0" V__2(op,b,d),"%0") : : "a" (p) : "memory")
#define V_OP_P(op,p,b,d)   __asm__ volatile (V__AN(V__1(0,b,d) "0x18+","0" V__2(op,b,d),"%0") : "+a" (p) : : "memory")
#define V_OP_O(op,p,o,b,d) __asm__ volatile (V__AN(V__1(0,b,d) "0x28+","0" V__2(op,b,d) ",%c1","%0") : : "a" (p), "i" (o) : "memory")

/* Load and store 16 bytes */
#define V_LOAD(p,d)        V_OP_M(0x03,p,d,0)
#define V_LOAD_P(p,d)      V_OP_P(0x03,p,d,0)
#define V_LOAD_O(p,o,d)    V_OP_O(0x03,p,o,d,0)
#define V_STORE(s,p)       V_OP_M(0x05,p,s,0)
#define V_STORE_P(s,p)     V_OP_P(0x05,p,s,0)
#define V_STORE_O(s,p,o)   V_OP_O(0x05,p,o,s,0)

/* The same value in every byte, word or long; x is an integer */
#define V_SPLATB(x,d)      __asm__ volatile (V__DN(V__1(0,0,d),"0x4041+(" #d ")%%16*256","%0") : : "d" ((long)(x)))
#define V_SPLATW(x,d)      __asm__ volatile (V__DN(V__1(0,0,d),"0xc041+(" #d ")%%16*256","%0") : : "d" ((long)(x)))
#define V_SPLATL(x,d)      __asm__ volatile (V__DN(V__1(0,0,d),"0x8041+(" #d ")%%16*256","%0") : : "d" ((long)(x)))
#define V_ZERO(d)          V_OP(0x0a,d,d,d)
#define V_MOVE(a,d)        V_OP(0x09,a,a,d)

/* d = b & a */
#define V_AND(a,b,d)       V_OP(0x08,a,b,d)
#define V_AND_M(p,b,d)     V_OP_M(0x08,p,b,d)
#define V_AND_P(p,b,d)     V_OP_P(0x08,p,b,d)
#define V_AND_O(p,o,b,d)   V_OP_O(0x08,p,o,b,d)

/* d = b | a */
#define V_OR(a,b,d)        V_OP(0x09,a,b,d)
#define V_OR_M(p,b,d)      V_OP_M(0x09,p,b,d)
#define V_OR_P(p,b,d)      V_OP_P(0x09,p,b,d)
#define V_OR_O(p,o,b,d)    V_OP_O(0x09,p,o,b,d)

/* d = b ^ a */
#define V_EOR(a,b,d)       V_OP(0x0a,a,b,d)
#define V_EOR_M(p,b,d)     V_OP_M(0x0a,p,b,d)
#define V_EOR_P(p,b,d)     V_OP_P(0x0a,p,b,d)
#define V_EOR_O(p,o,b,d)   V_OP_O(0x0a,p,o,b,d)

/* d = b & ~a */
#define V_ANDN(a,b,d)      V_OP(0x0b,a,b,d)
#define V_ANDN_M(p,b,d)    V_OP_M(0x0b,p,b,d)
#define V_ANDN_P(p,b,d)    V_OP_P(0x0b,p,b,d)
#define V_ANDN_O(p,o,b,d)  V_OP_O(0x0b,p,o,b,d)

/* d = ~(b | a) */
#define V_NOR(a,b,d)       V_OP(0x0c,a,b,d)
#define V_NOR_M(p,b,d)     V_OP_M(0x0c,p,b,d)
#define V_NOR_P(p,b,d)     V_OP_P(0x0c,p,b,d)
#define V_NOR_O(p,o,b,d)   V_OP_O(0x0c,p,o,b,d)

/* d = a where a bit of b is 1, else d */
#define V_BSEL(a,b,d)      V_OP(0x0d,a,b,d)
#define V_BSEL_M(p,b,d)    V_OP_M(0x0d,p,b,d)
#define V_BSEL_P(p,b,d)    V_OP_P(0x0d,p,b,d)
#define V_BSEL_O(p,o,b,d)  V_OP_O(0x0d,p,o,b,d)

/* d = b + a, 16 bytes */
#define V_ADDB(a,b,d)      V_OP(0x10,a,b,d)
#define V_ADDB_M(p,b,d)    V_OP_M(0x10,p,b,d)
#define V_ADDB_P(p,b,d)    V_OP_P(0x10,p,b,d)
#define V_ADDB_O(p,o,b,d)  V_OP_O(0x10,p,o,b,d)

/* d = b + a, 8 words */
#define V_ADDW(a,b,d)      V_OP(0x11,a,b,d)
#define V_ADDW_M(p,b,d)    V_OP_M(0x11,p,b,d)
#define V_ADDW_P(p,b,d)    V_OP_P(0x11,p,b,d)
#define V_ADDW_O(p,o,b,d)  V_OP_O(0x11,p,o,b,d)

/* d = b - a, 16 bytes */
#define V_SUBB(a,b,d)      V_OP(0x12,a,b,d)
#define V_SUBB_M(p,b,d)    V_OP_M(0x12,p,b,d)
#define V_SUBB_P(p,b,d)    V_OP_P(0x12,p,b,d)
#define V_SUBB_O(p,o,b,d)  V_OP_O(0x12,p,o,b,d)

/* d = b - a, 8 words */
#define V_SUBW(a,b,d)      V_OP(0x13,a,b,d)
#define V_SUBW_M(p,b,d)    V_OP_M(0x13,p,b,d)
#define V_SUBW_P(p,b,d)    V_OP_P(0x13,p,b,d)
#define V_SUBW_O(p,o,b,d)  V_OP_O(0x13,p,o,b,d)

/* d = b + a, 16 bytes, stops at 255 */
#define V_ADDUSB(a,b,d)    V_OP(0x14,a,b,d)
#define V_ADDUSB_M(p,b,d)  V_OP_M(0x14,p,b,d)
#define V_ADDUSB_P(p,b,d)  V_OP_P(0x14,p,b,d)
#define V_ADDUSB_O(p,o,b,d) V_OP_O(0x14,p,o,b,d)

/* d = b + a, 8 words, stops at 65535 */
#define V_ADDUSW(a,b,d)    V_OP(0x15,a,b,d)
#define V_ADDUSW_M(p,b,d)  V_OP_M(0x15,p,b,d)
#define V_ADDUSW_P(p,b,d)  V_OP_P(0x15,p,b,d)
#define V_ADDUSW_O(p,o,b,d) V_OP_O(0x15,p,o,b,d)

/* d = b - a, 16 bytes, stops at 0 */
#define V_SUBUSB(a,b,d)    V_OP(0x16,a,b,d)
#define V_SUBUSB_M(p,b,d)  V_OP_M(0x16,p,b,d)
#define V_SUBUSB_P(p,b,d)  V_OP_P(0x16,p,b,d)
#define V_SUBUSB_O(p,o,b,d) V_OP_O(0x16,p,o,b,d)

/* d = b - a, 8 words, stops at 0 */
#define V_SUBUSW(a,b,d)    V_OP(0x17,a,b,d)
#define V_SUBUSW_M(p,b,d)  V_OP_M(0x17,p,b,d)
#define V_SUBUSW_P(p,b,d)  V_OP_P(0x17,p,b,d)
#define V_SUBUSW_O(p,o,b,d) V_OP_O(0x17,p,o,b,d)

/* d = b * a >> 8, 8 signed words */
#define V_MUL88(a,b,d)     V_OP(0x18,a,b,d)
#define V_MUL88_M(p,b,d)   V_OP_M(0x18,p,b,d)
#define V_MUL88_P(p,b,d)   V_OP_P(0x18,p,b,d)
#define V_MUL88_O(p,o,b,d) V_OP_O(0x18,p,o,b,d)

/* d = b * a >> 16, 8 signed words */
#define V_MULHW(a,b,d)     V_OP(0x1a,a,b,d)
#define V_MULHW_M(p,b,d)   V_OP_M(0x1a,p,b,d)
#define V_MULHW_P(p,b,d)   V_OP_P(0x1a,p,b,d)
#define V_MULHW_O(p,o,b,d) V_OP_O(0x1a,p,o,b,d)

/* d = low word of b * a, 8 words */
#define V_MULLW(a,b,d)     V_OP(0x1b,a,b,d)
#define V_MULLW_M(p,b,d)   V_OP_M(0x1b,p,b,d)
#define V_MULLW_P(p,b,d)   V_OP_P(0x1b,p,b,d)
#define V_MULLW_O(p,o,b,d) V_OP_O(0x1b,p,o,b,d)

/* d = (b + a + 1) >> 1, 16 bytes */
#define V_AVGB(a,b,d)      V_OP(0x28,a,b,d)
#define V_AVGB_M(p,b,d)    V_OP_M(0x28,p,b,d)
#define V_AVGB_P(p,b,d)    V_OP_P(0x28,p,b,d)
#define V_AVGB_O(p,o,b,d)  V_OP_O(0x28,p,o,b,d)

/* d:d+1 = b0 a0 b1 a1 ... b15 a15 (bytes) */
#define V_MERGEB(a,b,d)    V_OP(0x22,a,b,d)
#define V_MERGEB_M(p,b,d)  V_OP_M(0x22,p,b,d)
#define V_MERGEB_P(p,b,d)  V_OP_P(0x22,p,b,d)
#define V_MERGEB_O(p,o,b,d) V_OP_O(0x22,p,o,b,d)

/* d:d+1 = b0 a0 b1 a1 ... b7 a7 (words) */
#define V_MERGEW(a,b,d)    V_OP(0x23,a,b,d)
#define V_MERGEW_M(p,b,d)  V_OP_M(0x23,p,b,d)
#define V_MERGEW_P(p,b,d)  V_OP_P(0x23,p,b,d)
#define V_MERGEW_O(p,o,b,d) V_OP_O(0x23,p,o,b,d)

/* d:d+1 = b0 a0 b1 a1 b2 a2 b3 a3 (longs) */
#define V_MERGEL(a,b,d)    V_OP(0x24,a,b,d)
#define V_MERGEL_M(p,b,d)  V_OP_M(0x24,p,b,d)
#define V_MERGEL_P(p,b,d)  V_OP_P(0x24,p,b,d)
#define V_MERGEL_O(p,o,b,d) V_OP_O(0x24,p,o,b,d)

/* d:d+1 = the 16 bytes of a as 16 words, upper bytes 0 */
#define V_UNPACKB(a,d)     V_OP(0x21,a,0,d)
#define V_UNPACKB_M(p,d)   V_OP_M(0x21,p,0,d)
#define V_UNPACKB_P(p,d)   V_OP_P(0x21,p,0,d)

/* The 8 signed words of b, then the 8 of c, as bytes: below 0 becomes 0, above 255 becomes 255. To memory. */
#define V_PACKUSWB_M(b,c,p) V_OP_M(0x06,p,c,b)
#define V_PACKUSWB_P(b,c,p) V_OP_P(0x06,p,c,b)

/* Pixels. a and b hold 4 pixels of A R G B, 8 bits each.
   MULA: alpha is the A byte of the pixel in a. alpha 0-254: colour = a + (b * alpha >> 8), stops at 255.
   alpha 255: colour = b. The A byte of the result is 0. */
#define V_MULA(a,b,d)      V_OP(0x19,a,b,d)
#define V_MULA_M(p,b,d)    V_OP_M(0x19,p,b,d)
#define V_MULA_P(p,b,d)    V_OP_P(0x19,p,b,d)

/* 8 pixels R5G6B5 p0-p7 to A R G B: d = p0 p1 p4 p5, d+1 = p2 p3 p6 p7, A = 0. PACKPIX is the way back. */
#define V_UNPACKPIX(a,d)   V_OP(0x20,a,0,d)
#define V_UNPACKPIX_M(p,d) V_OP_M(0x20,p,0,d)
#define V_UNPACKPIX_P(p,d) V_OP_P(0x20,p,0,d)
#define V_PACKPIX(b,c,d)   V_OP(0x07,d,c,b)
#define V_PACKPIX_M(b,c,p) V_OP_M(0x07,p,c,b)
#define V_PACKPIX_P(b,c,p) V_OP_P(0x07,p,c,b)

/* Minimum and maximum of 16 unsigned bytes. d must not be a or b. */
#define V_MINUB(a,b,d)     do { V_SUBUSB(a,b,d); V_SUBB(d,b,d); } while (0)
#define V_MAXUB(a,b,d)     do { V_SUBUSB(a,b,d); V_ADDB(a,d,d); } while (0)

#endif
