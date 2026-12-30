#!/usr/bin/env python3
"""Cắt sprite sheet hoạt ảnh của ChatGPT: mọi khung của một nhân vật cùng khổ, cùng đường chân, thân không giật ngang."""
import cv2, numpy as np, json, sys
from pathlib import Path
import importlib.util
H=Path(__file__).resolve().parent
src=(H/'cut_art.py').read_text().rsplit('main()',1)[0];ns={'__file__':str(H/'cut_art.py')};exec(src,ns)
rd,save,split=ns['rd'],ns['save'],ns['split']
def matte(im):
    "tách nền trắng; khe hở kín giữa tay và thân cũng trong suốt, mắt màu kem thì giữ"
    mn=im.min(2);white=(mn>228).astype('uint8')
    solid=cv2.morphologyEx(1-white,cv2.MORPH_CLOSE,np.ones((3,3),'uint8'))
    n,lab,st,_=cv2.connectedComponentsWithStats(1-solid,connectivity=4)
    border=set(np.unique(np.r_[lab[0],lab[-1],lab[:,0],lab[:,-1]]));bg=np.zeros_like(white)
    for i in range(1,n):
        if i in border or (st[i,4]>45 and np.median(mn[lab==i])>=251):bg[lab==i]=1
    fg=1-bg;n,lab,st,_=cv2.connectedComponentsWithStats(fg,connectivity=8)
    for i in range(1,n):
        if st[i,4]<400:fg[lab==i]=0
    ring=fg&cv2.dilate(1-fg,np.ones((5,5),'uint8'));f=im.astype('float32');a=fg.astype('float32')
    a=np.where(ring>0,np.minimum(a,np.clip((254-mn)/110,0,1)),a)
    col=np.where(a[...,None]>.02,(f-254*(1-a[...,None]))/np.maximum(a[...,None],.02),0)
    return np.dstack([np.clip(col,0,255),a*255]).astype('uint8')
def over(b,f):
    a=f[...,3:]/255.;o=b[...,3:]/255.;A=a+o*(1-a);c=(f[...,:3]*a+b[...,:3]*o*(1-a))/np.maximum(A,1e-4)
    return np.dstack([c,A*255]).astype('uint8')
def sheet(name,cols,rows,clips,head):
    s=rd('anim_'+name);ye=split(s,rows,1);F=[]
    for r in range(rows):
        row=s[ye[r]:ye[r+1]];xe=split(row,cols,0);fr=[]
        for c in range(cols):
            m=matte(cv2.copyMakeBorder(row[:,xe[c]:xe[c+1]],4,4,4,4,cv2.BORDER_CONSTANT,value=(254,)*3));ys,xs=np.where(m[...,3]>40);fr.append((m,xs,ys))
        base=max(f[2].max() for f in fr)
        F+=[(m,xs,ys,base) for m,xs,ys in fr]
    names=[(c,i) for c,n in clips for i in range(n)]
    def headx(xs,ys):k=ys<ys.min()+head;return np.median(xs[k])
    def feetx(xs,ys,b):k=ys>b-22;return (xs[k].min()+xs[k].max())/2
    ref=F[[i for i,(c,_) in enumerate(names) if c==('idle' if name=='hero' else 'walk')][0]]
    off=headx(ref[1],ref[2])-feetx(ref[1],ref[2],ref[3])
    P=[]
    for (c,i),(m,xs,ys,b) in zip(names,F):
        ax=feetx(xs,ys,ys.max()) if c in('atk','down') else headx(xs,ys)-off
        P.append((c,i,m,int(round(ax)),b))
    L=max(ax-np.where(m[...,3]>40)[1].min() for _,_,m,ax,_ in P);R=max(np.where(m[...,3]>40)[1].max()-ax for _,_,m,ax,_ in P)
    if name=='hero':L+=14
    U=max(b-np.where(m[...,3]>40)[0].min() for *_,m,_,b in [(p[0],p[1],p[2],p[3],p[4]) for p in P])
    W=2*max(L,R)+8;Hh=U+10;out={}
    for c,i,m,ax,b in P:
        ys,xs=np.where(m[...,3]>0);C=np.zeros((Hh,W,4),'uint8');dx=W//2-ax;dy=Hh-5-b
        x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
        cy0=max(0,y0+dy);sy=cy0-dy;ey=min(y1,Hh-dy);C[cy0:ey+dy,x0+dx:x1+dx]=m[sy:ey,x0:x1];out[c,i]=C
    return out,(W,Hh)
def bat():
    "gậy cắt từ khung vung 3, để đeo sau lưng khi đi và đứng"
    s=rd('anim_hero');m=matte(s[888:978,927:1060]);n,lab,st,_=cv2.connectedComponentsWithStats((m[...,3]>40).astype('uint8'));k=1+int(np.argmax(st[1:,4]));m[lab!=k]=0;M=np.float32([[1,0,60],[0,1,90]]);C=cv2.warpAffine(m,M,(280,280))
    return C
def main():
    H1,sz=sheet('hero',4,3,[('walk',6),('idle',2),('atk',4)],150)
    b=bat();c=(140,140);R=cv2.getRotationMatrix2D(c,92,1.12);br=cv2.warpAffine(b,R,(280,280),flags=cv2.INTER_AREA)
    ys,xs=np.where(br[...,3]>30);br=br[ys.min():ys.max()+1,xs.min():xs.max()+1]
    W,Hh=sz
    for (k,i),im in list(H1.items()):
        if k=='atk':continue
        # chỗ đầu ba lô: theo mép trái của tóc
        a=im[...,3]>40;top=np.where(a.any(1))[0].min();lx=np.where(a[top+40:top+130].any(0))[0].min()
        back=np.zeros_like(im);x=lx-22;y=top+34;x=max(0,x);h,w=br.shape[:2];h=min(h,Hh-y);back[y:y+h,x:x+w]=br[:h];H1[k,i]=over(back,im)
    S,ss=sheet('sham',5,3,[('walk',6),('atk',4),('hurt',1),('down',4)],110)
    Rn,rs=sheet('run',5,3,[('walk',6),('atk',4),('hurt',1),('down',4)],110)
    Fi=rd('anim_fire');xe=split(Fi,4,0);fr=[]
    for c in range(4):
        m=matte(Fi[:,xe[c]:xe[c+1]]);ys,xs=np.where(m[...,3]>40);k=ys>ys.max()-90;fr.append((m,(xs[k].min()+xs[k].max())//2,ys.max(),ys.min(),xs.min(),xs.max()))
    U=max(b-t for _,_,b,t,_,_ in fr);W=2*max(max(a-l,r-a) for _,a,_,_,l,r in fr)+8
    FF={}
    for i,(m,a,b,t,l,r) in enumerate(fr):
        C=np.zeros((U+10,W,4),'uint8');C[U+5-(b-t):U+6,W//2-(a-l):W//2-(a-l)+r-l+1]=m[t:b+1,l:r+1];FF['burn',i]=cv2.resize(C,None,fx=.72,fy=.72,interpolation=cv2.INTER_AREA)
    for n,d in(('hero',H1),('sham',S),('run',Rn),('fire',FF)):
        for (c,i),im in d.items():save(f'{n}_{c}{i+1}',im)
        a=[np.where(im[...,3]>40) for (c,i),im in d.items() if c in('idle','walk','burn')][-1]
        print(n,list(d.values())[0].shape,'cao',a[0].max()-a[0].min())
    return {'hero':H1,'sham':S,'run':Rn,'fire':FF}
if __name__=='__main__':
    D=main()
    if len(sys.argv)>1:
        rows=[]
        for n,d in D.items():
            r=np.hstack([v for v in d.values()]);bg=np.full(r.shape[:2]+(3,),(110,185,150),'uint8').astype(float);a=r[...,3:]/255.;rows.append((bg*(1-a)+r[...,:3]*a).astype('uint8'))
        w=max(x.shape[1] for x in rows);cv2.imwrite(sys.argv[1],cv2.resize(np.vstack([cv2.copyMakeBorder(x,0,4,0,w-x.shape[1],cv2.BORDER_CONSTANT) for x in rows]),None,fx=.42,fy=.42,interpolation=cv2.INTER_AREA))
