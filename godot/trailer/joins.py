# Every join in roughcut.mp4 laid out frame by frame (clips/joins0.jpg on), all of them or
# the shots named. Run from clips/, with cut.py's own printout saved there as cut.txt.
import subprocess,sys
from PIL import Image,ImageDraw
R=[l.split() for l in open('cut.txt') if l.startswith('  ')]
only=sys.argv[1:]
rows=[]
P=[]
for t,n in R[1:]:
    if only and n not in only: continue
    P.append((t,n,subprocess.Popen(['ffmpeg','-v','error','-y','-ss',str(float(t)-.35),'-t','1.3','-i','../roughcut.mp4','-vf','fps=6.2,scale=400:-1,tile=8x1','-frames:v','1',f'j_{n.replace("#","_")}.jpg'])))
for t,n,p in P:
    p.wait(); i=Image.open(f'j_{n.replace("#","_")}.jpg'); ImageDraw.Draw(i).text((6,6),f'{t} {n}',fill='yellow',font_size=26); rows.append(i)
h=rows[0].height; 
for k in range(0,len(rows),12):
    s=rows[k:k+12]; o=Image.new('RGB',(3200,h*len(s)))
    for j,i in enumerate(s): o.paste(i,(0,j*h))
    o.resize((2400,o.height*3//4)).save(f'joins{k//12}.jpg')
