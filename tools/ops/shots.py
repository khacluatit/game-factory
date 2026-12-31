from PIL import Image
import glob
L=sorted(glob.glob('/tmp/sh/screenshots/vi/*.png'))
for k in range(0,len(L),4):
    I=[Image.open(f).convert('RGB') for f in L[k:k+4]];h=1150
    I=[i.resize((int(i.width*h/i.height),h)) for i in I]
    S=Image.new('RGB',(sum(i.width for i in I)+30,h),'white');x=0
    for i in I:S.paste(i,(x,0));x+=i.width+10
    S.save(f'/tmp/q{k}.png')
