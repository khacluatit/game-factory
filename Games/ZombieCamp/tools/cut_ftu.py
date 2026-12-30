#!/usr/bin/env python3
"""Cắt sheet I (lửa 8 mức), J (Bác Tư), K (hiệu ứng) của ChatGPT cho bản 0.6."""
import cv2,numpy as np,sys
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_anim.py')}
exec((H/'cut_anim.py').read_text().rsplit("if __name__",1)[0],ns)
matte=ns['matte'];save=ns['save']
def box(m):ys,xs=np.where(m[...,3]>40);return xs.min(),xs.max()+1,ys.min(),ys.max()+1
def cells(f,cols=4,rows=2,d=41):
    s=cv2.imread(str(H/'art'/f));m=matte(cv2.copyMakeBorder(s,6,6,6,6,cv2.BORDER_CONSTANT,value=(254,)*3))
    a=(cv2.dilate(m[...,3],np.ones((d,d),'uint8'))>40).astype('uint8');n,l,st,ce=cv2.connectedComponentsWithStats(a);h,w=a.shape;out={}
    for i in range(1,n):
        c=int(ce[i][0]*cols/w);r=int(ce[i][1]*rows/h);t=out.setdefault((r,c),np.zeros_like(m));t[l==i]=m[l==i]
    return [out[k] for k in sorted(out)]
def pack(ms,names,w,foot,k):
    "mọi khung cùng khổ; foot trả về (x giữa, y đáy)"
    P=[(m,*foot(m)) for m in ms];L=max(x-box(m)[0] for m,x,_ in P);R=max(box(m)[1]-x for m,x,_ in P);U=max(y-box(m)[2] for m,_,y in P);D=max(box(m)[3]-y for m,_,y in P)
    W=2*max(L,R)+8;Hh=U+D+8
    for (m,x,y),n in zip(P,names):
        x0,x1,y0,y1=box(m);C=np.zeros((Hh,W,4),'uint8');C[4+U-(y-y0):4+U-(y-y0)+y1-y0,W//2-(x-x0):W//2-(x-x0)+x1-x0]=m[y0:y1,x0:x1]
        save(n,cv2.resize(C,None,fx=k,fy=k,interpolation=cv2.INTER_AREA))
    print(names[0],W*k,Hh*k,'chân',D+4)
def stone(m):
    "vòng đá: phần dưới cùng"
    x0,x1,y0,y1=box(m);a=m[y1-110:y1,:,3]>40;xs=np.where(a.any(0))[0];return (xs.min()+xs.max())//2,y1
def body(m):
    x0,x1,y0,y1=box(m);a=m[y0:y0+130,:,3]>40;xs=np.where(a.any(0))[0];return int(np.median(np.where(a)[1])),y1
if __name__=='__main__':
    pack(cells('sheet_fire.png'),[f'camp_fire{i+1}' for i in range(8)],0,stone,1)
    J=cells('sheet_tu.png');pack(J[:7],['tu_walk1','tu_walk2','tu_walk3','tu_walk4','tu_point','tu_wave','tu_wow'],0,body,.8)
    x0,x1,y0,y1=box(J[7]);save('hand',cv2.resize(J[7][y0-3:y1+3,x0-3:x1+3],None,fx=.7,fy=.7,interpolation=cv2.INTER_AREA))
    if (H/'art/sheet_fx.png').exists():
        for m,n,k in zip(cells('sheet_fx.png'),['fx_dust','fx_wood','fx_shine','fx_hit','fx_arrow','fx_map','fx_steps','fx_chest'],[.6,.7,.8,.7,.6,.8,.7,.8]):
            x0,x1,y0,y1=box(m);t=cv2.resize(m[y0:y1,x0:x1],None,fx=k,fy=k,interpolation=cv2.INTER_AREA);save(n,t);print(n,t.shape)
