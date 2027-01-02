# random high-pressure programs: many live values over calls, ints and doubles
import random,sys
N=int(sys.argv[1]); r=random.Random(N); nf=6
print('static unsigned A[64];static double F[32];')
if N%2: print('#define W(x) ((double)((int)(x)&0xfffff))')
else: # the same value through an asm with FP operands
    print('#ifdef __m68k__\n#define W(x) ({double _y,_x=(double)((int)(x)&0xfffff);__asm__("fintrz.x %1,%0":"=f"(_y):"f"(_x));_y;})')
    print('#else\n#define W(x) ((double)((int)(x)&0xfffff))\n#endif')
fs=[]
for k in range(nf):
    ni=r.randint(6,26); nd=r.randint(0,22); na=r.randint(0,3)
    b=[f'__attribute__((noinline)) static unsigned f{k}(unsigned n,double z,unsigned*p){{']
    b.append('unsigned '+','.join(f'i{j}=A[{r.randrange(64)}]+{j}' for j in range(ni))+',s=n;')
    if nd: b.append('double '+','.join(f'd{j}=F[{r.randrange(32)}]+{j}' for j in range(nd))+';')
    I=lambda:f'i{r.randrange(ni)}'; D=lambda:f'd{r.randrange(nd)}'
    b.append(f'for(unsigned x=0;x<{r.randint(2,6)};x++){{')
    for _ in range(r.randint(15,50)):
        c=r.random()
        if c<.45: b.append(f'{I()}{r.choice(["+=","^=","-=","|=","&="])}{I()}{r.choice(["+","^","-","*"])}{r.choice([I(),"x",str(r.randrange(99999))])};')
        elif c<.55: b.append(f'{I()}=({I()}<<{r.randrange(1,31)})|({I()}>>{r.randrange(1,31)});')
        elif c<.62: b.append(f'A[{I()}&63]^={I()};{I()}+=A[{I()}&63];')
        elif c<.67: b.append(f'{I()}=(short){I()}+(unsigned char){I()};')
        elif c<.72: b.append(f'if({I()}>{I()}){I()}+={I()};else {I()}^={I()};')
        elif c<.9 and nd: b.append(r.choice([f'{D()}=W({D()}+{D()}*2);',f'{D()}=W({D()}-{D()}*4);',f'if({D()}<{D()}){D()}=W({D()}*3+1);',f'{D()}=W((double)(int)({I()}&0xffff)+{D()});',f'F[{I()}&31]={D()};']))
        elif k: 
            g=r.randrange(k); dd=D() if nd else 'z'; b.append(f'{I()}+=f{g}({I()},{dd},p);')
    b.append('}')
    b.append('s^='+'^'.join(f'i{j}' for j in range(ni))+';')
    for j in range(nd): b.append(f'{{union{{double d;unsigned u[2];}}q;q.d=d{j};s=s*31+q.u[0]+q.u[1];}}')
    b.append('return s;}'); print('\n'.join(b))
print(f'unsigned t{N}(void)'+'{unsigned s=0,i;for(i=0;i<64;i++)A[i]=i*2654435761u;for(i=0;i<32;i++)F[i]=i*3+1;'+''.join(f's=s*33+f{k}({k+3},{k}.0,A);' for k in range(nf))+'return s;}')
