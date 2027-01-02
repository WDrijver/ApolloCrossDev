extern "C" {unsigned t121(void);unsigned t122(void);unsigned t123(void);}
#include <setjmp.h>
static unsigned A[64];static double F[32];static jmp_buf jb;static int dd;
struct D{unsigned x;D(unsigned a):x(a){dd++;}~D(){dd+=x;}};
template<int T> __attribute__((noinline)) static unsigned deep(unsigned n){
 unsigned a=A[0]+n,b=A[1],c=A[2],d=A[3],e=A[4],f=A[5],g=A[6],h=A[7],i=A[8],j=A[9],k=A[10],l=A[11],m=A[12],o=A[13],p=A[14],q=A[15],r=A[16],s=A[17],t=A[18],u=A[19],v=A[20],w=A[21],x=A[22],y=A[23];
 double z0=F[0],z1=F[1],z2=F[2],z3=F[3],z4=F[4],z5=F[5],z6=F[6],z7=F[7],z8=F[8],z9=F[9],za=F[10],zb=F[11];D q1(n&7);
 for(unsigned z=0;z<4;z++){if(n>1)a+=deep<T>(n-2);
  a+=b^z;b+=c;c^=d+a;d+=e;e^=f;f+=g;g^=h;h+=i;i^=j;j+=k;k^=l;l+=m;m^=o;o+=p;p^=q;q+=r;r^=s;s+=t;t^=u;u+=v;v^=w;w+=x;x^=y;y+=a;
  z0+=z1*.5;z1=z2-z0*.25;z2=z3*.5+1;z3=z4*.5;z4=z5+z3*.125;z5=z6*.5;z6=z7*.5;z7=z8*.25;z8=z9*.5;z9=za*.5;za=zb*.5;zb=z0*.5;
  if(z==2&&(n&1)){A[n&63]=a+y+x+w+v+u+t+s+r;F[n&31]=z0+z1+z2+z3+z4+z5+z6+z7+z8+z9+za+zb;if(T)longjmp(jb,(a&7)+1);throw a;}}
 return a^b^c^d^e^f^g^h^i^j^k^l^m^o^p^q^r^s^t^u^v^w^x^y^(unsigned)(int)(z0+z1+z2+z3+z4+z5+z6+z7+z8+z9+za+zb);}
__attribute__((noinline)) static unsigned mid(unsigned n){D d(n);return deep<0>(n)+d.x;}
__attribute__((noinline)) static unsigned ct(unsigned n){unsigned s=n*3,b=A[n],c=A[n+1],e=A[n+2];double f=F[n],g=F[n+1];
 for(unsigned i=0;i<4;i++){try{D d(i);s+=mid(n+i);f+=g*.5;b^=s;}catch(unsigned x){s^=x+b+c;c+=e;g=f*.5;}}return s+b+c+e+(unsigned)(int)(f+g);}
__attribute__((noinline)) static unsigned sj(unsigned n){int r=setjmp(jb);if(r)return n*r+A[n&63];return deep<1>(n)+n;}
static void in(){for(int i=0;i<64;i++)A[i]=i*2654435761u;for(int i=0;i<32;i++)F[i]=i*1.5+.25;dd=0;}
template<unsigned(*fn)(unsigned)> static unsigned run(){in();unsigned a=A[1],b=A[2],c=A[3],d=A[4],e=A[5],f=A[6],g=A[7],h=A[8],i=A[9],j=A[10],k=A[11],l=A[12],m=A[13],o=A[14],p=A[15],q=A[16];double x=F[1],y=F[2],z=F[3],w=F[4],u=F[5],v=F[6],t=F[7];
 for(unsigned n=0;n<9;n++){a+=fn(n);b^=a;c+=b;d^=c;e+=d;f^=e;g+=f;h^=g;i+=h;j^=i;k+=j;l^=k;m+=l;o^=m;p+=o;q^=p;x+=y*.5;y=z*.5;z=w*.5+1;w=u*.5;u=v*.25;v=t*.5;t=x*.5;}
 return a+b+c+d+e+f+g+h+i+j+k+l+m+o+p+q+dd+(unsigned)(int)(x+y+z+w+u+v+t);}
__attribute__((noinline)) static unsigned mid2(unsigned n){try{return ct(n)+mid(n|1);}catch(...){return A[n]+dd;}}
unsigned t121(void){return run<ct>();}
unsigned t122(void){return run<sj>();}
unsigned t123(void){return run<mid2>();}
