/* g653 (dev only): cc -O2 -o /tmp/g653_sun g653_sun.c -lm && /tmp/g653_sun <g653_sun.gd's file> > pairs.txt
   Looks down the sun's rays at the whole level, one ray every CELL m. Two answers per ray: the first solid face of any kind, and the
   first one the engine draws into the shadow (one-sided faces only from the front). Where they differ, light falls through.
   Prints: area m2, blocker, what gets the light, mean fall in m, x y z of the landing (mean of the biggest 1 m patch). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#define CELL 0.05f
#define GAP 0.12f
static float B[9]; static float *wa,*wf; static int *ia,*ifr; static int W,H; static float u0,v0_;
typedef struct{int a,b;long n;double fall,x,y,z;} P; static P*tab; static int cap=1<<18;
static P*get(int a,int b){unsigned h=(a*73856093u)^(b*19349663u);for(;;h++){P*p=&tab[h&(cap-1)];if(!p->n){p->a=a;p->b=b;return p;}if(p->a==a&&p->b==b)return p;}}
static int cmp(const void*x,const void*y){long d=((P*)y)->n-((P*)x)->n;return d>0?1:d<0?-1:0;}
int main(int c,char**v){FILE*f=fopen(v[1],"rb");fread(B,4,9,f);long at=ftell(f);
 float lo[2]={1e9,1e9},hi[2]={-1e9,-1e9};
 for(int pass=0;pass<2;pass++){fseek(f,at,SEEK_SET);uint32_t h[5];
  if(pass){for(int k=0;k<2;k++){if(lo[k]<-450)lo[k]=-450;if(hi[k]>450)hi[k]=450;}u0=lo[0];v0_=lo[1];W=(hi[0]-lo[0])/CELL+2;H=(hi[1]-lo[1])/CELL+2;fprintf(stderr,"%d x %d\n",W,H);
   long N=(long)W*H;wa=malloc(4*N);wf=malloc(4*N);ia=malloc(4*N);ifr=malloc(4*N);for(long i=0;i<N;i++){wa[i]=wf[i]=-1e9;ia[i]=ifr[i]=-1;}}
  while(fread(h,4,5,f)==5){float*p=malloc(12*(size_t)h[3]+12);int*ix=malloc(4*(size_t)h[4]+4);fread(p,12,h[3],f);fread(ix,4,h[4],f);
   for(uint32_t i=0;i<h[3];i++){float x=p[3*i],y=p[3*i+1],z=p[3*i+2];for(int k=0;k<3;k++)p[3*i+k]=x*B[3*k]+y*B[3*k+1]+z*B[3*k+2];
    if(!pass)for(int k=0;k<2;k++){if(p[3*i+k]<lo[k])lo[k]=p[3*i+k];if(p[3*i+k]>hi[k])hi[k]=p[3*i+k];}}
   if(pass)for(uint32_t t=0;t+2<h[4];t+=3){float*a=p+3*ix[t],*b=p+3*ix[t+1],*q=p+3*ix[t+2];
     float ax=(a[0]-u0)/CELL,ay=(a[1]-v0_)/CELL,bx=(b[0]-u0)/CELL,by=(b[1]-v0_)/CELL,cx=(q[0]-u0)/CELL,cy=(q[1]-v0_)/CELL;
     float d=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax);if(fabsf(d)<1e-9)continue;
     int front=(d<0)^(h[2]!=0);int thru=h[1]&&!front;   /* clockwise = front; rt,up,s is right-handed seen from the sun */
     int x0=ceilf(fminf(ax,fminf(bx,cx))),x1=floorf(fmaxf(ax,fmaxf(bx,cx))),y0=ceilf(fminf(ay,fminf(by,cy))),y1=floorf(fmaxf(ay,fmaxf(by,cy)));
     if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=W)x1=W-1;if(y1>=H)y1=H-1;
     for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float s=((x-ax)*(cy-ay)-(y-ay)*(cx-ax))/d,r=((bx-ax)*(y-ay)-(by-ay)*(x-ax))/d;
      if(s<-1e-4||r<-1e-4||s+r>1.0001)continue;float w=a[2]+s*(b[2]-a[2])+r*(q[2]-a[2]);long i=(long)y*W+x;
      if(w>wa[i]){wa[i]=w;ia[i]=h[0];}if(!thru&&w>wf[i]){wf[i]=w;ifr[i]=h[0];}}}
   free(p);free(ix);}}
 tab=calloc(cap,sizeof(P));long tot=0;
 for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){long i=(long)y*W+x;if(ifr[i]<0||wa[i]-wf[i]<GAP)continue;
   int ok=1;for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){long j=i+dy*W+dx;if(ifr[j]<0||wa[j]-wf[j]<GAP)ok=0;}if(!ok)continue;   /* hairlines left out */
   P*p=get(ia[i],ifr[i]);p->n++;p->fall+=wa[i]-wf[i];float u=x*CELL+u0,q=y*CELL+v0_,w=wf[i];p->x+=u*B[0]+q*B[3]+w*B[6];p->y+=u*B[1]+q*B[4]+w*B[7];p->z+=u*B[2]+q*B[5]+w*B[8];tot++;}
 qsort(tab,cap,sizeof(P),cmp);fprintf(stderr,"light through: %.1f m2\n",tot*CELL*CELL);
 for(int i=0;i<cap&&tab[i].n>4;i++){P*p=&tab[i];double n=p->n;printf("%.3f\t%d\t%d\t%.2f\t%.1f %.1f %.1f\n",n*CELL*CELL,p->a,p->b,p->fall/n,p->x/n,p->y/n,p->z/n);}
}
