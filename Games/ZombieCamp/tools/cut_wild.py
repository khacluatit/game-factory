#!/usr/bin/env python3
"""Cảnh ngoài trại bản 0.8.1: cắt 15 vật cảnh và pha bốn nền trận theo chương từ nền gốc."""
import cv2,numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_ftu.py')}
exec((H/'cut_ftu.py').read_text().rsplit("if __name__",1)[0],ns)
N='w_claw w_face w_stump w_thorn w_eyes w_bus w_car w_barb w_sign w_lamp w_house w_tires w_log w_crows w_tent'.split()
L=ns['cells']('sheet_wild.png',5,3,9);assert len(L)==15,len(L)
for m,n in zip(L,N):
    x0,x1,y0,y1=ns['box'](m);ns['save'](n,m[max(0,y0-3):y1+3,max(0,x0-3):x1+3])
A=H.parent/'Resources/Assets.xcassets/ground.imageset/ground.jpg'
g=cv2.imread(str(A));h=cv2.cvtColor(g,cv2.COLOR_BGR2HSV).astype(float)
# đường đất: sắc cam (hue thấp); còn lại là cỏ và bụi
p=np.clip((27-h[...,0])/6,0,1);p=cv2.GaussianBlur(cv2.medianBlur((p*255).astype('uint8'),7),(0,0),2)/255.
def mix(grass,path):
    "mỗi phần: (hue, hệ số đậm, hệ số sáng)"
    o=[]
    for hue,s,v in(grass,path):
        q=h.copy();q[...,0]=hue+(h[...,0]-h[...,0].mean())*.12;q[...,1]*=s;q[...,2]*=v
        o.append(cv2.cvtColor(np.clip(q,0,[179,255,255]).astype('uint8'),cv2.COLOR_HSV2BGR).astype(float))
    return (o[0]*(1-p[...,None])+o[1]*p[...,None]).clip(0,255).astype('uint8')
T={'ground_1':((34,.62,.72),(17,.62,.74)),'ground_2':((42,.36,.70),(20,.22,.66)),'ground_3':((15,.50,.66),(20,.26,.76)),'ground_4':((100,.34,.66),(105,.17,.84))}
for n,(a,b) in T.items():ns['ns']['save'](n,mix(a,b),'jpg',3) if 'ns' in ns else ns['save'](n,mix(a,b),'jpg',3)
