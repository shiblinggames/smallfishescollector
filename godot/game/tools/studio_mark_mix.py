"""How the studio mark's sound was mixed (port_art/studio/studio-mark.ogg, 2026-12-29).
Run beside k1.wav (ElevenLabs generation KARJ8uWk1Q0JnkN48KuS, the wooden piece), c1.wav
(O9HBG1er0bXe5piZM76N, the chord) and c3.wav (Py3ZLXGHPwcXILGJ502V, the single note), each
44.1 kHz mono. Writes mark_dice.wav (the one in the game: clicks and the chord, Kong's pick) and
mark_tune.wav (the same with a climbing note under each click).
"""
import numpy as np, wave, subprocess
R=44100
def rd(f):
    w=wave.open(f); return np.frombuffer(w.readframes(w.getnframes()),dtype=np.int16)/32768.
def on(x):
    i=np.argmax(abs(x)>0.25*abs(x).max()); x=x[max(0,i-88):].copy(); x[:44]*=np.linspace(0,1,44); x[-2000:]*=np.linspace(1,0,2000); return x/abs(x).max()
def pit(x,st):
    r=2**(st/12); n=int(len(x)/r); return np.interp(np.arange(n)*r,np.arange(len(x)),x)
k,ch,nt=on(rd('k1.wav')),on(rd('c1.wav')),on(rd('c3.wav'))
hits=[(.13,.35,3),(.30,.75,0),(.47,.7,2),(.60,.8,-1),(.77,.75,1),(.93,.9,-2)]
end=1.10; L=int(3.6*R); rng=np.random.default_rng(4)
def mk(melody):
    o=np.zeros((L,2))
    def put(x,t,g,pan=0):
        i=int(t*R); x=x[:L-i]; o[i:i+len(x),0]+=x*g*(1-pan*.4); o[i:i+len(x),1]+=x*g*(1+pan*.4)
    kg=.34 if melody else .5
    for j,(t,g,p) in enumerate(hits): put(pit(k,p),t,g*kg,[-.6,-.4,.5,-.2,.6,.3][j])
    put(pit(k,-5),end,kg*.8)
    if melody:                       # the recorded A4, moved: D F# A B D
        for (t,_,_),st,g in zip(hits[1:],[-7,-3,0,2,5],[.2,.2,.23,.23,.26]): put(pit(nt,st),t,g,.2 if st>0 else -.2)
    put(ch,end,.55); put(pit(ch,-12),end,.3); put(pit(nt,9),end+.02,.12,.4)
    ir=rng.normal(size=(int(.7*R),2))*np.exp(-np.arange(int(.7*R))/(.16*R))[:,None]; ir=np.apply_along_axis(lambda c:np.convolve(c,np.ones(9)/9,'same'),0,ir)
    n=1<<18
    for c in (0,1):
        wet=np.fft.irfft(np.fft.rfft(o[:,c],n)*np.fft.rfft(ir[:,c]/np.sqrt((ir[:,c]**2).sum()),n),n)[:L]; o[:,c]+=.16*wet
    o[-int(.7*R):]*=np.linspace(1,0,int(.7*R))[:,None]**1.5
    return o/abs(o).max()*.7
for name,m in (('dice',0),('tune',1)):
    o=mk(m); w=wave.open(f'mark_{name}.wav','wb'); w.setnchannels(2);w.setsampwidth(2);w.setframerate(R);w.writeframes((o*32767).astype('<i2').tobytes());w.close()
    a=abs(o).max(1); print(name,'loudest at %.2fs'%(a.argmax()/R),'rms by .3s',[round(float(20*np.log10(np.sqrt((o[int(i*.3*R):int((i+1)*.3*R)]**2).mean())+1e-6))) for i in range(12)])
