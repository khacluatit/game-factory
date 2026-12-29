#!/usr/bin/env python3
"""Tổng hợp 8 tiếng động (không dùng mẫu âm thanh ngoài)."""
import numpy as np, wave
from pathlib import Path
O=Path(__file__).resolve().parent.parent/'Resources';R=44100;rng=np.random.default_rng(3)
t=lambda d:np.arange(int(R*d))/R
def tone(f0,f1,d,k=8,sq=0):
    x=t(d);f=f0*(f1/f0)**(x/d);y=np.sin(2*np.pi*np.cumsum(f)/R);y=(1-sq)*y+sq*np.sign(y)*.5;return y*np.exp(-k*x)
def noise(d,k=20,lp=.3):
    n=rng.standard_normal(int(R*d));y=np.zeros_like(n);a=0
    for i,v in enumerate(n):a+=lp*(v-a);y[i]=a
    return y/np.abs(y).max()*np.exp(-k*t(d))
def mix(*p):
    L=max(int(o*R)+len(y) for o,y,_ in p);z=np.zeros(L)
    for o,y,g in p:z[int(o*R):int(o*R)+len(y)]+=g*y
    return z
S={'tap':mix((0,tone(620,480,.07,40),.6)),
'collect':mix((0,tone(660,700,.12,18),.5),(.07,tone(990,1020,.18,14),.5)),
'build':mix((0,noise(.09,40,.25),.9),(.13,noise(.09,40,.3),.9),(.26,noise(.12,35,.35),1),(.26,tone(180,120,.15,20),.5)),
'shot':mix((0,noise(.09,45,.5),.7),(0,tone(420,130,.09,28,.3),.5)),
'hit':mix((0,noise(.07,45,.18),.9),(0,tone(200,90,.1,25),.7)),
'defeat':mix((0,tone(330,90,.28,9,.25),.6),(.02,noise(.12,30,.1),.4)),
'fire_hurt':mix((0,noise(.3,12,.12),.8),(0,tone(150,70,.3,9),.7)),
'wave':mix((0,tone(523,523,.2,9),.45),(.13,tone(659,659,.2,9),.45),(.26,tone(784,784,.45,6),.5))}
for k,y in S.items():
    y=y/np.abs(y).max()*.8;y[-200:]*=np.linspace(1,0,200)
    with wave.open(str(O/f'{k}.wav'),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((y*32767).astype('<i2').tobytes())

# ---- 0.3: thêm tiếng và nhạc nền
def save(name,y,rate=R,peak=.8):
    y=y/np.abs(y).max()*peak
    with wave.open(str(O/f'{name}.wav'),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes((y*32767).astype('<i2').tobytes())
def groan(f,d):
    "tiếng gừ ngộ nghĩnh: sóng răng cưa trầm rung nhẹ, lọc mềm"
    x=t(d);p=f*(1+.05*np.sin(2*np.pi*6*x)+.25*np.sin(np.pi*x/d));ph=np.cumsum(p)/R
    y=2*(ph%1)-1;a=0;o=np.zeros_like(y)
    for i,v in enumerate(y):a+=.09*(v-a);o[i]=a
    return o*np.sin(np.pi*np.clip(x/d,0,1))**.7
S2={'groan':mix((0,groan(92,.55),1)),
'thud':mix((0,noise(.08,45,.12),.9),(0,tone(140,80,.1,28),.8)),
'crash':mix((0,noise(.45,9,.2),1),(.05,noise(.12,30,.4),.7),(.16,noise(.12,30,.35),.6),(.3,noise(.14,25,.3),.5),(0,tone(120,55,.35,9),.8)),
'card':mix((0,noise(.12,25,.6),.35),(.05,tone(784,784,.2,12),.5),(.13,tone(1047,1047,.35,8),.5)),
'upgrade':mix((0,noise(.07,45,.3),.8),(.12,noise(.07,45,.35),.8),(.24,tone(523,523,.16,12),.5),(.33,tone(659,659,.16,12),.5),(.42,tone(988,988,.5,6),.5)),
'star':mix((0,tone(880,900,.12,16),.5),(.07,tone(1320,1330,.45,7),.5)),
'win':mix(*[(i*.13,tone(f,f,.5 if i<4 else 1.1,6 if i<4 else 3),.45) for i,f in enumerate((523,659,784,1047,1319))],(.52,tone(784,784,1.1,3),.3)),
'lose':mix(*[(i*.24,tone(f,f*.985,.6 if i<3 else 1.2,4 if i<3 else 2.4,.1),.45) for i,f in enumerate((440,415,392,330))])}
for k,y in S2.items():
    y=y.copy();n=min(300,len(y));y[-n:]*=np.linspace(1,0,n);save(k,y)

# Nhạc nền 16 ô nhịp La thứ, 100 nhịp/phút, tự lặp liền mạch (đuôi tiếng được gấp về đầu)
M=22050;B=60/100;N=int(16*4*B*M);z=np.zeros(N)
hz=lambda m:440*2**((m-69)/12)
def put(beat,y,g):
    i=int(beat*B*M)%N;y=y*g
    while len(y):
        n=min(len(y),N-i);z[i:i+n]+=y[:n];y=y[n:];i=0
def pluck(m,d,bright=.5):
    n=int(M*d);L=int(M/hz(m));buf=rng.uniform(-1,1,L);buf=np.convolve(buf,np.ones(3)/3,'same');o=np.zeros(n)
    for i in range(n):
        v=buf[i%L];o[i]=v;buf[i%L]=(.5+bright*.01)*v*.985+(.5-bright*.01)*buf[(i+1)%L]*.985
    return o*np.exp(-2.2*np.arange(n)/M)
def marimba(m,d=.6):
    x=np.arange(int(M*d))/M;f=hz(m);return (np.sin(2*np.pi*f*x)+.35*np.sin(2*np.pi*4*f*x)*np.exp(-18*x))*np.exp(-7*x)*np.minimum(1,x*400)
def tick(d,k,lp):
    n=rng.standard_normal(int(M*d));y=np.diff(n,prepend=0) if lp else n;return y*np.exp(-k*np.arange(len(y))/M)
def block(f):x=np.arange(int(M*.09))/M;return np.sin(2*np.pi*f*x)*np.exp(-45*x)
def kick():x=np.arange(int(M*.16))/M;return np.sin(2*np.pi*(55*x+3.2*(1-np.exp(-30*x))))*np.exp(-20*x)
# gốc hợp âm (bè trầm) và ba nốt đệm
C={'Am':(45,(57,60,64)),'F':(41,(57,60,65)),'E':(40,(56,59,64)),'C':(48,(55,60,64)),'Dm':(38,(57,62,65)),'G':(43,(55,59,62))}
prog='Am Am F E Am C Dm E F G Am Am Dm Am E Am'.split()
mel=[[(0,69),(.5,72),(1.5,71),(2,69),(3,64)],[(0,69),(.5,72),(1.5,76),(2.5,74),(3,72)],[(0,77),(1,76),(1.5,74),(2,72),(3,69)],[(0,71),(.5,68),(1.5,71),(2.5,76)],
[(0,69),(.5,72),(1.5,71),(2,69),(3,64)],[(0,67),(.5,72),(1.5,76),(2.5,79),(3,76)],[(0,77),(.5,74),(1.5,69),(2.5,74)],[(0,76),(1,74),(1.5,71),(2.5,68)],
[(0,72),(.5,72),(1,77),(2,76),(3,74)],[(0,74),(.5,71),(1.5,67),(2.5,71),(3,74)],[(0,72),(1.5,69),(2.5,64)],[(1,69),(1.5,71),(2,72),(3,76)],
[(0,77),(.5,76),(1.5,74),(2.5,69)],[(0,76),(.5,72),(1.5,69),(2.5,64)],[(0,68),(1,71),(1.5,74),(2.5,71)],[(0,69),(1.5,64),(2.5,69)]]
for b,c in enumerate(prog):
    r,ch=C[c];o=b*4
    for q,m in((0,r),(1.5,r),(2,r+7),(3,r+(12 if b%2 else 7))):put(o+q,pluck(m,.7),.9)
    for q in(1,3):[put(o+q,pluck(n,.35,.2),.28) for n in ch]
    for q,m in mel[b]:put(o+q,marimba(m),.34)
    for q in range(8):put(o+q/2,tick(.05,70,True),.035 if q%2 else .055)
    put(o,kick(),.6);put(o+2.5,kick(),.45)
    for q in((1,1.75,3) if b%4<3 else (1,1.5,2,2.5,3,3.5)):put(o+q,block(880 if q in(1,3) else 660),.14)
save('music',np.tanh(z*1.1),M,.75)
