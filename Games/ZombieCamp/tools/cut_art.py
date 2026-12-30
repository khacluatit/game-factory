#!/usr/bin/env python3
"""Cắt tranh của ChatGPT (tools/art) thành asset cho game: tách nền trắng, dựng bản đồ, nền, icon."""
import json, cv2, numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;A=H.parent/'Resources/Assets.xcassets'
rd=lambda n:cv2.imread(str(next((H/'art').glob(n+'.*'))))
def save(name,im,ext='png',scale=3):
    d=A/f'{name}.imageset';d.mkdir(parents=True,exist_ok=True)
    for f in d.iterdir():f.unlink()
    cv2.imwrite(str(d/f'{name}.{ext}'),im,[cv2.IMWRITE_JPEG_QUALITY,90] if ext=='jpg' else [])
    (d/'Contents.json').write_text(json.dumps({"images":[{"idiom":"universal","filename":f"{name}.{ext}","scale":f"{scale}x"}],"info":{"author":"xcode","version":1}}))
def cut(sheet,box,holes=0):
    x0,y0,x1,y1=box;p=6;im=sheet[max(0,y0):y1,max(0,x0):x1];im=cv2.copyMakeBorder(im,p,p,p,p,cv2.BORDER_CONSTANT,value=(254,254,254))
    white=(im.min(2)>228).astype('uint8')
    # khép các khe trắng nhỏ của nét chì để nền không tràn vào trong hình
    solid=cv2.morphologyEx(1-white,cv2.MORPH_CLOSE,np.ones((3,3),'uint8'))
    n,lab,st,_=cv2.connectedComponentsWithStats(1-solid,connectivity=4)
    bg=np.zeros_like(white)
    border=set(np.unique(np.r_[lab[0],lab[-1],lab[:,0],lab[:,-1]]))
    for i in range(1,n):
        if i in border or (holes and st[i,4]>holes):bg[lab==i]=1
    fg=1-bg
    n,lab,st,_=cv2.connectedComponentsWithStats(fg,connectivity=8)
    for i in range(1,n):
        if st[i,4]<250:fg[lab==i]=0
    # viền: độ trong theo độ trắng rồi khử màu trắng lẫn vào
    ring=fg&cv2.dilate(1-fg,np.ones((5,5),'uint8'))
    f=im.astype('float32');a=fg.astype('float32')
    soft=np.clip((254-f.min(2))/110,0,1);a=np.where(ring>0,np.minimum(a,soft),a)
    col=np.where(a[...,None]>.02,(f-254*(1-a[...,None]))/np.maximum(a[...,None],.02),0)
    out=np.dstack([np.clip(col,0,255),a*255]).astype('uint8')
    ys,xs=np.where(out[...,3]>20);return out[ys.min():ys.max()+1,xs.min():xs.max()+1]
def cells(sheet,cols,rows,xe,ye):
    return [(xe[c],ye[r],xe[c+1],ye[r+1]) for r in range(rows) for c in range(cols)]
def split(sheet,n,axis,lo=0,hi=None):
    "tìm khe trắng gần các vạch chia đều"
    ink=(sheet.min(2)<200).sum(axis)[lo:hi];L=len(ink);e=[lo]
    for i in range(1,n):
        c=L*i//n;w=L//n//3;k=ink[c-w:c+w];m=k.min();idx=np.where(k==m)[0];e.append(lo+c-w+int(np.median(idx)))
    return e+[lo+L]
def main():
    s1=rd('sheet1');s2=rd('sheet2')[4:,6:1380]
    names1=['hero','hero_hit','sham','sham_hit','run','run_hit','tower','tower_hurt','fence','fence_hurt','fire','logs']
    ye=split(s1,3,1)
    for r in range(3):
        row=s1[ye[r]:ye[r+1]];xe=split(row,4,0)
        for c in range(4):
            k=names1[r*4+c];im=cut(row,(xe[c],0,xe[c+1],row.shape[0]),40 if k[:5] in('tower','fence') else 0)
            
            if k[:4]!='hero':save(k,im)  # Minh nay lấy ở cut_world.py
            print(k,im.shape)
    names2=['wood','wreck','rubble','tree','gear','log','boom','star'];ye=split(s2,2,1)
    for r in range(2):
        row=s2[ye[r]:ye[r+1]];xe=split(row,4,0)
        for c in range(4):
            k=names2[r*4+c];im=cut(row,(xe[c],0,xe[c+1],row.shape[0]),900 if k=='gear' else 0);save(k,im);print(k,im.shape)
    for k,n in(('home_bg','home'),('win_bg','win'),('lose_bg','lose')):save(k,rd(n) if n!='lose' else rd(n)[4:-4,4:-4],'jpg')
    # Bản đồ: kéo dài hai đầu bằng chính nét vẽ để vừa màn hình dài mà không méo
    g=rd('ground')[4:-4,4:-4];h,w=g.shape[:2]
    def blend(a,b,o):
        t=np.linspace(0,1,o)[:,None,None];m=(a[-o:]*(1-t)+b[:o]*t).astype('uint8');return np.vstack([a[:-o],m,b[o:]])
    # Nối riêng nửa trái và nửa phải ở chỗ không có cây (đường đất ở đây thẳng đứng nên vẫn khớp)
    E=410
    def ext(half,end,start,o):return blend(half[end-E-start:end+o//2],half[start-o//2:],o)
    l=ext(g[:,:w//2+20],690,230,36);r=ext(g[:,w//2-20:],634,222,12)
    n=min(len(l),len(r));t=np.linspace(0,1,40)[None,:,None]
    m=(l[:n,-40:]*(1-t)+r[:n,:40]*t).astype('uint8');g2=np.hstack([l[:n,:-40],m,r[:n,40:]])
    low=g[h-190:h-20];g2=blend(g2,low,60)
    g2=g2[:,32:w-32];save('ground',g2,'jpg');print('ground',g2.shape)
    i=rd('icon');n=min(i.shape[:2])-26;i=i[26:26+n-26,(i.shape[1]-n)//2+13:][:,:n-26]
    d=A/'AppIcon.appiconset';cv2.imwrite(str(d/'icon.png'),cv2.resize(i,(1024,1024),interpolation=cv2.INTER_AREA));print('icon',i.shape)
main()
