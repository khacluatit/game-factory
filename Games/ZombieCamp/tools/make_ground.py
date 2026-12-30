#!/usr/bin/env python3
"""Chất liệu cỏ và đất lặp liền mạch, lấy từ tranh nền trận của ChatGPT."""
import cv2,numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_art.py')};exec((H/'cut_art.py').read_text().rsplit('main()',1)[0],ns)
g=cv2.imread(str(H/'art/ground.jpg'));rng=np.random.default_rng(4)
def tile(srcs,p,n=1024,k=1100):
    y,x=np.mgrid[0:p,0:p]/(p-1)*2-1;m=np.clip((1-np.maximum(abs(x),abs(y)))*4,0,1)[...,None]
    mean=np.mean([s.reshape(-1,3).mean(0) for s in srcs],0);out=np.zeros((n,n,3))+mean
    for i in range(k):
        s=srcs[i%len(srcs)].astype(float);h,wd=s.shape[:2];sy,sx=rng.integers(h-p+1),rng.integers(wd-p+1)
        t=(s-cv2.GaussianBlur(s,(0,0),30)*.85+mean*.85)[sy:sy+p,sx:sx+p]
        ix=np.ix_((rng.integers(n)+np.arange(p))%n,(rng.integers(n)+np.arange(p))%n);out[ix]=out[ix]*(1-m)+t*m
    return np.clip(out,0,255).astype('uint8')
ns['save']('g_grass',tile([g[20:180,385:640],g[480:620,385:560],g[1300:1470,280:560]],130),'jpg',1)
ns['save']('g_sand',tile([g[1000:1150,420:590],g[1050:1200,450:600]],140),'jpg',1)
