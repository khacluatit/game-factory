#!/usr/bin/env python3
"""Cắt hoạt ảnh zombie mới bản 0.8 (cùng khuôn 5 × 3 với Lừ Đừ). Lưu tranh gốc vào tools/art/anim_<tên>.png trước."""
import cv2,numpy as np,sys
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_anim.py')}
exec((H/'cut_anim.py').read_text().rsplit("if __name__",1)[0],ns)
clips=[('walk',6),('atk',4),('hurt',1),('down',4)]
for n,head,k in(('blanket',110,1),('sneezer',110,1),('stilts',120,1.07),('rider',110,1),('gate',130,1),('market',130,1)):
    if not (H/f'art/anim_{n}.png').exists() or (len(sys.argv)>1 and n not in sys.argv[1:]):continue
    S,_=ns['sheet'](n,5,3,clips,head)
    for (c,i),im in S.items():
        if k!=1:im=cv2.resize(im,None,fx=k,fy=k,interpolation=cv2.INTER_AREA if k<1 else cv2.INTER_CUBIC)
        ns['save'](f'{n}_{c}{i+1}',im)
    a=S['walk',0];y=np.where(a[...,3]>40)[0];print(n,a.shape,'cao',y.max()-y.min())
