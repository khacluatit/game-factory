#!/usr/bin/env python3
"""Cắt sheet E: sao đạt, sao chưa đạt, huy hiệu cấp 2."""
import cv2, numpy as np, sys
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_anim.py')}
exec((H/'cut_anim.py').read_text().rsplit("if __name__",1)[0],ns)
s=ns['rd']('sheet_star');out=[]
for n,x0,x1,w in(('star_on',90,660,240),('star_off',800,1370,240),('badge2',1500,2090,120)):
    m=ns['matte'](s[:,x0:x1]);ys,xs=np.where(m[...,3]>40);m=m[ys.min()-3:ys.max()+4,xs.min()-3:xs.max()+4]
    m=cv2.resize(m,(w,int(m.shape[0]*w/m.shape[1])),interpolation=cv2.INTER_AREA);ns['save'](n,m);out.append(m);print(n,m.shape)
if len(sys.argv)>1:
    bg=np.full((260,640,3),(110,185,150),'uint8').astype(float);x=10
    for m in out:
        h,w=m.shape[:2];a=m[...,3:]/255.;bg[10:10+h,x:x+w]=bg[10:10+h,x:x+w]*(1-a)+m[...,:3]*a;x+=w+10
    cv2.imwrite(sys.argv[1],bg)
