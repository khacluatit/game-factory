#!/usr/bin/env python3
"""Cắt sheet O (hiệu ứng chiến đấu) và P (công trình, đồ trong trại) cho bản 0.7."""
import cv2,numpy as np
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_ftu.py')}
exec((H/'cut_ftu.py').read_text().rsplit("if __name__",1)[0],ns)
for f,N in (('sheet_fight.png',[('fx_swing',.62),('fx_impact',.55),('fx_ko',.8),('fx_muzzle',.45),('fx_pebble',.5),('fx_rise',.62),('fx_soul',.62),('fx_smoke',.8)]),
            ('sheet_props.png',[('fx_crack',.6),('fx_planks',.7),('i_book',.6),('board',.9),('radio',.9),('heart',.45),('lantern',.95),('chest_open',.8)])):
    for m,(n,k) in zip(ns['cells'](f,4,2,31),N):
        x0,x1,y0,y1=ns['box'](m);t=cv2.resize(m[max(0,y0-3):y1+3,max(0,x0-3):x1+3],None,fx=k,fy=k,interpolation=cv2.INTER_AREA);ns['save'](n,t);print(n,t.shape)
