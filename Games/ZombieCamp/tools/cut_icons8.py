#!/usr/bin/env python3
"""Cắt biểu tượng bản 0.8: thẻ, thẻ kết hợp, đồ nghề đồng đội, món ăn, trang trí."""
import cv2,numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_ftu.py')}
exec((H/'cut_ftu.py').read_text().rsplit("if __name__",1)[0],ns)
K='heavy quick pierce crit wide echo tower reload shot range fire twin wall mend guardFire trap heart bond horn swift bag luck scrap start'.split()
X='flame whirl star thorn rain spin undying hoard'.split()
S=[('sheet_cards.png',6,4,9,['k_'+k for k in K],1),
   ('sheet_combo.png',5,4,9,['x_'+k for k in X]+[f'a_{i}' for i in range(12)],1),
   ('sheet_food.png',4,4,9,[f'd_{i}' for i in range(12)]+['ember','firetree','card_more','watch'],1),
   ('sheet_decor.png',5,3,9,[f'o_{i}' for i in range(1,16)],1.1)]
for f,c,r,d,N,k in S:
    if not (H/'art'/f).exists():continue
    # chia theo ô: gộp mọi mảnh có tâm trong ô
    L=ns['cells'](f,c,r,d);print(f,len(L));assert len(L)==len(N)
    for m,n in zip(L,N):
        x0,x1,y0,y1=ns['box'](m);t=m[max(0,y0-3):y1+3,max(0,x0-3):x1+3]
        ns['save'](n,cv2.resize(t,None,fx=k,fy=k,interpolation=cv2.INTER_AREA) if k!=1 else t)
