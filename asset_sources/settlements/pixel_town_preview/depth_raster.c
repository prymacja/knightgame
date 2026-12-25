/* Diagnostic orthographic depth rasterizer, executed on source triangles only.
 * Coordinates are in native pixels with pixel centers at integer + 0.5;
 * depth in metres along the orthographic view vector (larger is nearer).
 * No raster interpolation of pigment, no dependence on the game renderer.
 */
#include <math.h>
#include <stddef.h>

void raster_depth(float *depth, int width, int height, const float *vertices,
                  const int *triangles, int triangle_count) {
    for (int i=0;i<triangle_count;i++) {
        const float *a=vertices + 3*triangles[i*3];
        const float *b=vertices + 3*triangles[i*3+1];
        const float *c=vertices + 3*triangles[i*3+2];
        const float ax=a[0], ay=a[1], bx=b[0], by=b[1], cx=c[0], cy=c[1];
        const float den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy);
        if(fabsf(den)<1e-8f) continue;
        int x0=(int)floorf(fminf(ax,fminf(bx,cx)));
        int y0=(int)floorf(fminf(ay,fminf(by,cy)));
        int x1=(int)ceilf(fmaxf(ax,fmaxf(bx,cx)));
        int y1=(int)ceilf(fmaxf(ay,fmaxf(by,cy)));
        if(x0<0)x0=0;if(y0<0)y0=0;if(x1>width)x1=width;if(y1>height)y1=height;
        for(int y=y0;y<y1;y++) for(int x=x0;x<x1;x++) {
            const float dx=x+.5f-cx,dy=y+.5f-cy;
            const float u=((by-cy)*dx+(cx-bx)*dy)/den;
            const float v=((cy-ay)*dx+(ax-cx)*dy)/den;
            const float w=1-u-v;
            if(u>=-1e-5f && v>=-1e-5f && w>=-1e-5f) {
                const float z=u*a[2]+v*b[2]+w*c[2];
                float *out=depth+(size_t)y*width+x;
                if(z>*out)*out=z;
            }
        }
    }
}
