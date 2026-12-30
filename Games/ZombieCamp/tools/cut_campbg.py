#!/usr/bin/env python3
"""Nền trại từ tools/art/camp_bg.jpg."""
import cv2
from pathlib import Path
H=Path(__file__).resolve().parent;ns={'__file__':str(H/'cut_anim.py')}
exec((H/'cut_anim.py').read_text().rsplit("if __name__",1)[0],ns)
ns['save']('camp_bg',cv2.imread(str(H/'art/camp_bg.jpg')),'jpg')
