# Writes movem_probe.s and movem_probe.c: every form of datastm, dataldm, fstorem.d and
# floadm.d with 1 to 24 registers, each compared with moves of single registers.
forms=[('-(%a0)',0),('(%a0)+',0),('(%a0)',0),('(64,%a0)',64)]
s=['\t.text']; t=[]
for cls,size,start0 in(('d',4,8),('fp',8,8)):
  for start in(8,16):
    for n in range(1,33-start):
      for f,(ea,off) in enumerate(forms):
        for store in(1,0):
          if store==0 and f==0: continue
          if store==1 and f==1 and 0: continue
          nm=f'p_{cls}{start}_{n}_{f}_{store}'
          s+=[f'\t.globl _{nm}',f'_{nm}:','\tmove.l (4,%sp),%a0','\tmove.l (8,%sp),%a1']
          for i in range(24):
            s.append(f'\tmove.l (%a1)+,%d{8+i}' if cls=='d' else f'\tfload.d (%a1)+,%fp{8+i}')
          op={('d',1):'datastm',('d',0):'dataldm',('fp',1):'fstorem.d',('fp',0):'floadm.d'}[cls,store]
          s.append(f'\t{op} %{cls}{start},#{n},{ea}' if store else f'\t{op} {ea},%{cls}{start},#{n}')
          s.append('\tmove.l (12,%sp),%a1')
          for i in range(24):
            s.append(f'\tmove.l %d{8+i},(%a1)+' if cls=='d' else f'\tfstore.d %fp{8+i},(%a1)+')
          s+=['\tmove.l %a0,%d0','\trts']
          t.append((nm,size,start,n,f,off,store))
open('movem_probe.s','w').write('\n'.join(s)+'\n')
c=['#include <stdio.h>','#include <string.h>','typedef unsigned long U;']
c+=[f'extern U *{x[0]}(U*,U*,U*);' for x in t]
c.append('static const struct{const char*n;U*(*f)(U*,U*,U*);int size,start,cnt,form,off,store;}T[]={')
c+=[f'{{"{x[0]}",{x[0]},{x[1]},{x[2]},{x[3]},{x[4]},{x[5]},{x[6]}}},' for x in t]
c.append(r'''};
/* mem: 64 longs in front, 64 of space, 64 behind */
static U mem[200],want[200],regs[48],out[48],wout[48];
int main(void){int i,j,k,bad=0;
for(k=0;k<sizeof T/sizeof*T;k++){int w=T[k].size/4,n=T[k].cnt*w,b=64,at;
 for(i=0;i<200;i++)want[i]=mem[i]=w==2&&!(i&1)?0x41000000+i*0x111:0x5A000000+i*0x1111;
 for(i=0;i<48;i++)regs[i]=wout[i]=w==2&&!(i&1)?0x40100000+i*0x123:0xC3000000+i*0x1357;
 at=b+T[k].off/4-(T[k].form==0?n:0);
 for(i=0;i<n;i++){j=(T[k].start-8)*w+i;if(T[k].store)want[at+i]=regs[j];else wout[j]=mem[at+i];}
 U*e=T[k].f(mem+b,regs,out),*x=mem+b+(T[k].form==0?-n:T[k].form==1?n:0);
 i=(e!=x)|(memcmp(mem,want,sizeof mem)?2:0)|(memcmp(out,wout,24*T[k].size)?4:0);
 if(i){bad++;printf("%s %s%s%s\n",T[k].n,i&1?" address":"",i&2?" memory":"",i&4?" registers":"");fflush(stdout);}}
printf("%d of %d wrong\n",bad,k);return 0;}''')
open('movem_probe.c','w').write('\n'.join(c)+'\n')
