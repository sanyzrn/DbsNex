// Offline height-field for the Damavand illustration. No images or DEM required.
// Produce six grayscale alpha plates with render.sh. The light comes from either side.
#include <cstdio>
#include <cmath>
#include <algorithm>
#include <array>
using namespace std;
const int W=1600,H=544;
double mix(double a,double b,double f){return a+(b-a)*f;}
double sat(double a){return clamp(a,0.,1.);}
double hash(int a,int b){unsigned n=a*9184823u+b*50933293u;n^=n>>15;n*=0x85ebca6bu; n^=n>>13;return double(n&65535)/32768.-1;}
double noise(double x,double y){
 int i=floor(x),j=floor(y);x-=i;y-=j;
 return mix(mix(hash(i,j),hash(i+1,j),x),mix(hash(i,j+1),hash(i+1,j+1),x),y);
}
double terrain(double x,double z) {
 double r=hypot(x,z),a=atan2(x,z),t=r/300.;
 double bump=noise(x*.023,z*.025)*2.9+noise(x*.09,z*.09)*1.5;
 a+=.09*sin(r*.026+a*4)+bump/(r+45);
 double d= min(105.,r);
 double ridges=0;
 for(double f=3.2;f<150;f*=2.13)
   ridges+=(.42-abs(noise(a*f,r*f*.00185+f)))*d*1.28/f;
 double cone=237*(1-pow(max(0.,(r-6.)/351.),.78));
 return cone+ridges+bump+noise(x*.28,z*.26)*.8+noise(x*.89,z*.87)*.34
   +t*(8*sin(a*4+1)+9*sin(a*6-1.8)+5*sin(a*9));
}
unsigned char dataOut[6][H][W];
int main(){
 static double surface[W+2][1100];
 for(int j=0;j<1100;j++)for(int i=0;i<W+2;i++) surface[i][j]=terrain((i-W/2-1)*.5,(j-140)*.5);
 for(int i=1;i<=W;i++){
 int limit=H;
 for(int j=1098;j>0;j--){
  double h=surface[i][j], z=(j-140)*.5;
  int top=clamp(int(2*(249-h+z*.059)),0,H);
  if(top>=limit) continue;
  double dx=surface[i+1][j]-surface[i-1][j],dz=surface[i][j+1]-surface[i][j-1];
  double norm=sqrt(1+dx*dx+dz*dz);
  double s=(h-151)/27.-(norm-1.27)*2.4+noise(i*.04,j*.04)*.96+noise(i*.16,j*.15)*.75+noise(i*.43,j*.38)*.32;
  for(int y=top;y<limit;y++){
   double grain=hash(i,y)*.077;
   auto light=[&](int dir){
    double f=(.57+dir*.95*dx-.21*dz)/norm;
    double l=sat(.55*f+.44-dir*(i-800)/580.+grain);
    return .3*l+.7*round(l*6)/6;
   };
   double p[]={1,light(1),light(-1),sat(.5+s*1.5),sat(.5+(s+3.0)*1.5),sat(.5+(s-1.26)*1.5)};
   for(int k=0;k<6;k++)dataOut[k][y][i-1]=255*p[k]+.5;
  }
  limit=top;
 }
 }
 for(auto &plate:dataOut) for(auto &row:plate) for(auto alpha:row){putchar(255);putchar(alpha);}
}
