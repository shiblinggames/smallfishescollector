# magenta out: how magenta a pixel is sets how see-through it is; the magenta is taken back out of its color
import sys, numpy as np
from PIL import Image
a=np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(float)/255
r,g,b=a[...,0],a[...,1],a[...,2]
m=np.clip(np.minimum(r,b)-g,0,1)
al=1-np.clip((m-0.06)/0.82,0,1)
al[al<0.1]=0
# only what touches the fish: grown out from its solid middle, a few pixels
near=al>0.9
def grow(m):
    p=np.pad(m,1); return p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:]|m
core=np.zeros_like(near); core[al.shape[0]//2,al.shape[1]//2]=True
while True:
    n=grow(core)&(al>0.35)
    if (n==core).all(): break
    core=n
for _ in range(3): core=grow(core)&(al>0)
print('left out',int(((al>0)&~core).sum())); al=al*core
c=a.copy()
s=(al>0)&(al<1)
for i,k in enumerate((1.,0.,1.)): c[...,i][s]=np.clip((a[...,i][s]-k*(1-al[s]))/al[s],0,1)
# edge pixels take the color of the nearest solid one
have=al>=0.97; col=np.where(have[...,None],c,0)
for _ in range(12):
    p=np.pad(have,1); q=np.pad(col,((1,1),(1,1),(0,0)))
    n=np.zeros(have.shape); t=np.zeros(col.shape)
    for dy in(0,1,2):
        for dx in(0,1,2):
            H,W=have.shape; h=p[dy:dy+H,dx:dx+W]; n+=h; t+=q[dy:dy+H,dx:dx+W]*h[...,None]
    new=(~have)&(n>0); col[new]=t[new]/n[new][:,None]; have=have|new
c=np.where(have[...,None],col,c)
o=Image.fromarray((np.dstack([c,al])*255).round().astype('uint8'),'RGBA')
x0,y0,x1,y1=Image.fromarray(((al>0.03)*255).astype('uint8')).getbbox()
o=o.crop((x0-4,y0-4,x1+4,y1+4)); o.save(sys.argv[2]); print(o.size)
