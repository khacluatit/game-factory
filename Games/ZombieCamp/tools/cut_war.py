#!/usr/bin/env python3
"""Cắt tranh doanh trại: 9 tướng (champs_1..3.jpg) và 7 nhà, 2 biểu tượng (war_1..3.jpg). Mỗi tệp là một hàng ba hình."""
import cv2,numpy as np,json,sys
from pathlib import Path
H=Path(__file__).resolve().parent;A=H.parent/'Resources/Assets.xcassets'
def row(f):
    s=cv2.imread(str(H/'art'/f));s[:24,-24:]=255
    g=s.min(2);bg=(g>238).astype('uint8')
    # nền: vùng trắng nối ra mép, và lỗ trắng tinh bên trong (giữa dây cung, vòng dây)
    n,l,st,_=cv2.connectedComponentsWithStats(bg,connectivity=4)
    edge=set(l[0])|set(l[-1])|set(l[:,0])|set(l[:,-1]);m=np.zeros_like(bg)
    for i in range(1,n):
        px=s[l==i]
        if i in edge or (st[i,4]>140 and px.mean()>246):m[l==i]=1
    ink=1-m;n,l,st,ce=cv2.connectedComponentsWithStats(cv2.dilate(ink,np.ones((5,5))),connectivity=8)
    big=[i for i in range(1,n) if st[i,4]>15000 and st[i,1]>60 and st[i,1]+st[i,3]<690]
    big=sorted(big,key=lambda i:-st[i,4])[:3];big.sort(key=lambda i:ce[i,0]);out=[]
    for i in big:
        x,y,w,h=st[i,:4]
        # gộp mảnh nhỏ nằm trong khung
        keep=(l==i)
        for k in range(1,n):
            if k!=i and st[k,4]>30 and x<=ce[k,0]<=x+w and y<=ce[k,1]<=y+h:keep|=(l==k)
        a=(ink*keep).astype('float32')*255;a=cv2.GaussianBlur(a,(3,3),0.8);a=np.clip((a-70)*1.5,0,255)
        c=s.astype('float32');im=np.dstack([c,a])[max(0,y-2):y+h+2,max(0,x-2):x+w+2]
        out.append(im)
    return out
def save(n,im,size):
    k=size/max(im.shape[:2]);im=cv2.resize(im,None,fx=k,fy=k,interpolation=cv2.INTER_AREA)
    d=A/f'{n}.imageset';d.mkdir(exist_ok=True);cv2.imwrite(str(d/f'{n}.png'),im)
    json.dump({"images":[{"idiom":"universal","filename":f"{n}.png","scale":"3x"}],"info":{"author":"xcode","version":1}},open(d/'Contents.json','w'));return im
sets={'champs':[[f'v_{r*3+c}' for c in range(3)] for r in range(3)],'war':[['b_pot','b_bike','b_sling'],['b_hq','b_hall','b_clinic'],['b_garage','rush','gem']]}
prev=[]
for s,R in sets.items():
    for r,names in enumerate(R):
        f=f'{s}_{r+1}.jpg'
        if not (H/'art'/f).exists():continue
        I=row(f);assert len(I)==3,(f,len(I))
        for n,im in zip(names,I):prev.append(save(n,im,150 if n in('rush','gem') else 420));print(n,prev[-1].shape)
if len(sys.argv)>1:
    W=np.full((440*((len(prev)+4)//5),2150,3),(110,185,150),'float32')
    for i,im in enumerate(prev):
        y,x=i//5*440+5,i%5*430+5;h,w=im.shape[:2];a=im[...,3:]/255;W[y:y+h,x:x+w]=W[y:y+h,x:x+w]*(1-a)+im[...,:3]*a
    cv2.imwrite(sys.argv[1],W)
