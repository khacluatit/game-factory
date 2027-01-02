"""Ghép hình lẻ của troops.py thành bảng hình cho game: python3 pack.py <thư mục hình lẻ>"""
import sys,os,json
from PIL import Image
D=sys.argv[1];A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../Resources/Assets.xcassets/')
def put(n,im):
    os.makedirs(A+n+'.imageset',exist_ok=True);im.quantize(200,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(f'{A}{n}.imageset/{n}.png',optimize=True)
    json.dump({"images":[{"filename":n+".png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1}},open(f'{A}{n}.imageset/Contents.json','w'))
    print(n,im.size,os.path.getsize(f'{A}{n}.imageset/{n}.png')//1024,'KB')
def sheet(n,rows,k):
    W=Image.new('RGBA',(len(rows[0])*k,len(rows)*k))
    for y,r in enumerate(rows):
        for x,f in enumerate(r):W.paste(Image.open(f'{D}/{f}.png').convert('RGBA').resize((k,k),Image.LANCZOS),(x*k,y*k))
    put(n,W)
sheet('sh_troops',[[f'u{a}{e}_{f}' for f in range(8)] for a in range(3) for e in(0,1)],112)
sheet('sh_front',[[f'f{a}_{f}' for f in(0,1,2,3,4,8)] for a in range(3)],112)
sheet('sh_trucks',[[f't{a}_{k}' for k in range(16)] for a in range(3)],144)
for a in range(3):
    for e in(0,1):put(f'arm_{a}{e}',Image.open(f'{D}/p{a}{e}.png').convert('RGBA'))
put('fx_pot',Image.open(f'{D}/pot.png').convert('RGBA'))
