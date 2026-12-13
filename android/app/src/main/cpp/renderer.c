/* Adaptation's native new-tab raster renderer. No Qt or Python dependency. */
#include <math.h>
#include <stdint.h>
#include <stddef.h>

#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API __attribute__((visibility("default")))
#endif

static double clamp(double v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }
static double smooth(double a, double b, double x) {
    double t = clamp((x-a)/(b-a)); return t*t*(3-2*t);
}

API int adaptation_renderer_version(void) { return 1; }

/* Caller owns an RGBA8 buffer. Stride and dimensions are validated before writing. */
API int adaptation_render(uint8_t *pixels, int width, int height, int stride, int dark) {
    if (!pixels || width < 1 || height < 1 || width > 8192 || height > 8192 ||
        stride < width * 4) return -1;
    for (int y = 0; y < height; ++y) {
        for (int x = 0; x < width; ++x) {
            double u = (double)x/width, v = (double)y/height;
            double glow = exp(-((u-.84)*(u-.84)*7 + (v-.36)*(v-.36)*6));
            double wave = .5 + .5*sin(u*7.5 + v*4.0);
            double r = dark ? 23 : 247;
            double g = dark ? 29 : 248;
            double b = dark ? 28 : 243;
            r += glow*(dark ? 8 : -11); g += glow*(dark ? 13 : -7); b += glow*(dark ? 10 : -12);
            /* Fine contour lines, swept toward the bottom right. */
            double field = sqrt((u-1.12)*(u-1.12)*.65 + (v-.24)*(v-.24)*.42);
            double line = pow(.5+.5*cos(field*195 + wave*2.4), 36);
            double fade = smooth(.38, .98, u) * smooth(.13, .85, v);
            double ink = line*fade*(dark ? 13 : -12);
            size_t i = (size_t)y*(size_t)stride + (size_t)x*4;
            pixels[i] = (uint8_t)(r+ink); pixels[i+1] = (uint8_t)(g+ink);
            pixels[i+2] = (uint8_t)(b+ink); pixels[i+3] = 255;
        }
    }
    return 0;
}


static unsigned hash2(unsigned x,unsigned y) {
    unsigned h=x*374761393u+y*668265263u; h=(h^(h>>13))*1274126177u; return h^(h>>16);
}
static void wallpaper(uint8_t *pixels,int width,int height,int theme) {
    for(int y=0;y<height;y++)for(int x=0;x<width;x++){
        double u=(double)x/width,v=(double)y/height,r=0,g=0,b=0;
        if(theme==1 || theme==4 || theme==3){
            /* Distant ranges, coastal mist and reflected evening light. */
            int warm=theme==4, pine=theme==3;
            double sky=smooth(.0,.70,v),sx=warm?.82:.19;
            double dx=u-sx,dy=(v-.31)*height/width;
            double haze=exp(-(dx*dx+dy*dy)*14);
            r=warm?44+175*sky+47*haze:pine?13+85*sky+36*haze:11+107*sky+52*haze;
            g=warm?34+88*sky+34*haze:pine?50+106*sky+48*haze:36+122*sky+45*haze;
            b=warm?89+31*sky+18*haze:pine?61+80*sky+31*haze:89+105*sky+37*haze;
            double radius=warm?.053:.031;
            double disk=1-smooth(radius-.001,radius+.001,sqrt(dx*dx+dy*dy));
            r+=(255-r)*disk;g+=((warm?212:245)-g)*disk;b+=((warm?159:245)-b)*disk;
            double wisps=pow(.5+.5*sin(89*v+3*sin(u*6)+.4*sin(31*u+v*17)),8)*haze;
            r+=wisps*17;g+=wisps*11;b+=wisps*7;
            for(int layer=0;layer<4;layer++){
                double ridge=.38+.085*layer+.12*sin(3.5*u+layer*.7)+.042*sin(13*u+layer*3)+.017*sin(35*u+layer)+.008*sin(83*u)+.003*sin(243*u);
                if(v>ridge){
                    double light=1.-layer*.23;
                    r=(warm?165:pine?58:72)*light;g=(warm?72:pine?125:118)*light;b=(warm?106:pine?122:160)*light;
                }
            }
            if(v>.665){
                double d=(v-.665)/.335;
                double flicker=sin(370*v+3*sin(32*u+v*40)+.6*sin(97*u+v*52));
                double reflection=exp(-dx*dx/(.002+.018*d))*(.4+.6*flicker*flicker);
                r=(warm?145:pine?40:33)*(1-.8*d)+reflection*(warm?130:68);
                g=(warm?79:pine?111:112)*(1-.72*d)+reflection*90;
                b=(warm?120:pine?116:168)*(1-.65*d)+reflection*68;
                double wave=pow(.5+.5*flicker,12)*(6+23*d);
                r+=wave;g+=wave;b+=wave;
            }
            for(int layer=0;layer<2;layer++){
                double coast=.94+.085*layer-.33*pow(fabs(2*u-1),2)+.04*sin(12*u+layer*5)+.009*sin(82*u);
                if(pine){
                    double spacing=layer?.028:.014;
                    int cell=(int)(u/spacing);
                    double h=(.06+.21*(hash2(cell,layer)%1000)/1000.)*(.65+fabs(2*u-1));
                    double k=(v-coast+h)/h;
                    if(k>0 && fabs(u-(cell+.5)*spacing)<spacing*k*(.54+.15*sin(k*49)+.045*sin(150*k)))coast=v-.01;
                }
                if(v>coast){r=12-6*layer;g=(pine?49:28)-13*layer;b=(pine?48:54)-17*layer;}
            }
        } else if(theme==2){ /* Cosmic: violet nebula, stars and a shaded planet. */
            double dust=exp(-pow(v-.88+.74*u+.075*sin(8*u),2)*65)*(.3+.7*(hash2(x,y)%100)/100.);
            double cloud=exp(-pow(v-.62+.16*sin(u*6),2)*18)*(.5+.5*sin(u*5+v*3));
            r=9+cloud*64+dust*50;g=13+cloud*29+dust*45;b=31+cloud*100+dust*90;
            double dx=u-.83,dy=(v-.26)*(double)height/width,dist=sqrt(dx*dx+dy*dy);
            if(dist<.105){double light=clamp((.105-dist)*12+.25+dx*3);r=22+light*42;g=38+light*75;b=73+light*105;}
            unsigned cell=hash2((unsigned)x/3,(unsigned)y/3);
            if(cell%569==0 && x%3==1 && y%3==1){r=200;g=215;b=245;}
            double glow=exp(-pow(dist-.11,2)*8000)*.3;r+=glow*80;g+=glow*90;b+=glow*130;
        } else if(theme==5){ /* Aurora curtains above a midnight ridge. */
            r=5+8*v;g=16+12*v;b=34+20*v;
            double ribbon=.31+.15*sin(u*7)+.05*sin(u*19)+.025*sin(39*u+v*3);
            double glow=exp(-pow((v-ribbon)*9,2))*(.55+.45*pow(.5+.5*sin(u*170+v*18+4*sin(51*u)),3));
            r+=glow*40;g+=glow*190;b+=glow*125;
            double violet=exp(-pow((v-ribbon+.1)*18,2));r+=violet*75;b+=violet*110;
            if(hash2(x/2,y/2)%1103==0 && x%2==0 && y%2==0){r=170;g=200;b=230;}
            if(v>.79+.04*sin(u*19)+.025*sin(u*43)){r=5;g=12;b=20;}
        }
        /* A subtle vignette keeps foreground search content legible. */
        double grain=((int)(hash2(x,y)%101)-50)*.042; r+=grain;g+=grain;b+=grain;
        double shade=.94-.42*exp(-((u-.5)*(u-.5)*6+(v-.42)*(v-.42)*7));
        size_t i=((size_t)y*width+x)*4;
        pixels[i]=(uint8_t)(clamp(r*shade/255)*255);
        pixels[i+1]=(uint8_t)(clamp(g*shade/255)*255);
        pixels[i+2]=(uint8_t)(clamp(b*shade/255)*255);pixels[i+3]=255;
    }
}

#ifdef ADAPTATION_STANDALONE
#include <stdio.h>
#include <stdlib.h>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#endif
int main(int argc, char **argv) {
    if (argc != 4 && argc != 5) return 2;
    int w = atoi(argv[1]), h = atoi(argv[2]), dark = atoi(argv[3]);
    if (w < 1 || w > 8192 || h < 1 || h > 8192) return 2;
    size_t length = (size_t)w * (size_t)h * 4;
    uint8_t *buffer = (uint8_t *)malloc(length);
    if (!buffer) return 3;
    int theme=argc==5 ? atoi(argv[4]) : 0;
    if(theme<0 || theme>5){free(buffer);return 2;}
    if(theme) wallpaper(buffer,w,h,theme);
    else if (adaptation_render(buffer,w,h,w*4,dark)) { free(buffer); return 4; }
#ifdef _WIN32
    _setmode(1, _O_BINARY);
#endif
    size_t written = fwrite(buffer,1,length,stdout);
    free(buffer);
    return written == length ? 0 : 5;
}
#endif
