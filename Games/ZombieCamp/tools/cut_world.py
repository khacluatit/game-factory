#!/usr/bin/env python3
"""Cắt người sáu châu (sheet L, M): cùng một tỉ lệ để cao thấp đúng như tranh."""
import cv2,numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_ftu.py')}
exec((H/'cut_ftu.py').read_text().rsplit("if __name__",1)[0],ns)
def run(f,rows,names,k):
    for m,n in zip(ns['cells'](f,4,rows,13),names):
        q=k*{'p_3':.8,'p_10':.9,'robot':.8}.get(n,1);x0,x1,y0,y1=ns['box'](m);t=cv2.resize(m[max(0,y0-3):y1+3,max(0,x0-3):x1+3],None,fx=q,fy=q,interpolation=cv2.INTER_AREA);ns['save'](n,t);print(n,t.shape)
if __name__=='__main__':
    run('sheet_world1.png',2,['p_1','p_2','p_3','p_4','p_5','p_6','p_7','p_8'],.76)
    if (H/'art/sheet_world2.png').exists():run('sheet_world2.png',1,['p_9','p_10','p_11','robot'],.69)
    # Minh: đứng cầm gậy, trúng đòn, ôm củi, nhặt đồ
    for m,n in zip(ns['cells']('sheet_minh.png',4,1,13),['hero','hero_hit','hero_carry','hero_pick']):
        x0,x1,y0,y1=ns['box'](m);t=cv2.resize(m[max(0,y0-3):y1+3,max(0,x0-3):x1+3],None,fx=.76,fy=.76,interpolation=cv2.INTER_AREA);t=cv2.copyMakeBorder(t,346-6-t.shape[0],6,(388-t.shape[1])//2,388-t.shape[1]-(388-t.shape[1])//2,cv2.BORDER_CONSTANT) if n in('hero_carry','hero_pick') else t  # cùng khổ với khung đi
        ns['save'](n,t);print(n,t.shape)
