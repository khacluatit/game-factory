#!/usr/bin/env python3
"""Cắt sheet F (6 công trình trại) và sheet G (4 người sống sót, 4 biểu tượng)."""
import cv2, numpy as np, sys
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_anim.py')}
exec((H/'cut_anim.py').read_text().rsplit("if __name__",1)[0],ns)
out=[]
def cut(sheet,rows,names,size):
    s=ns['rd'](sheet);ye=ns['split'](s,rows,1);n=len(names)//rows
    for r in range(rows):
        row=s[ye[r]:ye[r+1]];xe=ns['split'](row,n,0)
        for c in range(n):
            nm=names[r*n+c];m=ns['matte'](cv2.copyMakeBorder(row[:,xe[c]:xe[c+1]],4,4,4,4,cv2.BORDER_CONSTANT,value=(254,)*3))
            ys,xs=np.where(m[...,3]>40);m=m[max(0,ys.min()-3):ys.max()+4,max(0,xs.min()-3):xs.max()+4]
            w=size[r];h=int(m.shape[0]*w/m.shape[1])
            if r and sheet=='sheet_people':h=min(h,190);w=int(m.shape[1]*h/m.shape[0])
            m=cv2.resize(m,(w,h),interpolation=cv2.INTER_AREA);ns['save'](nm,m);out.append(m);print(nm,m.shape)
cut('sheet_camp',2,['c_fire','c_wood','c_iron','c_kitchen','c_tent','c_shop'],[400,400])
cut('sheet_people',2,['p_0','p_1','p_2','p_3','i_food','i_time','i_gift','i_task'],[230,190])
if len(sys.argv)>1:
    W=np.full((820,1700,3),(110,185,150),'uint8').astype(float);x=y=10
    for m in out:
        h,w=m.shape[:2]
        if x+w>1690:x=10;y+=400
        a=m[...,3:]/255.;W[y:y+h,x:x+w]=W[y:y+h,x:x+w]*(1-a)+m[...,:3]*a;x+=w+10
    cv2.imwrite(sys.argv[1],W)
