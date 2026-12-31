cd ${GF:-$PWD}; git fetch -q origin shots/ZombieCamp && rm -rf /tmp/sh && mkdir /tmp/sh && git archive FETCH_HEAD screenshots | tar x -C /tmp/sh; git log -1 --format=%cd FETCH_HEAD; python3 tools/ops/shots.py; python3 - <<'E'
from PIL import Image
import glob
L=sorted(glob.glob('/tmp/sh/screenshots/demo/*.jpg'));print(len(L),L[-1:])
for k in (0,1):
    M=L[k*39:k*39+39];h=300;I=[Image.open(f).convert('RGB') for f in M];I=[i.resize((int(i.width*h/i.height),h)) for i in I]
    if not I: continue
    w=I[0].width+6;S=Image.new('RGB',(13*w,3*(h+6)),'white')
    for n,i in enumerate(I):S.paste(i,(n%13*w,n//13*(h+6)))
    S.save(f'/tmp/e{k}.png')
E
