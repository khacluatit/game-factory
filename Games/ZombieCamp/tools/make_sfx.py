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
