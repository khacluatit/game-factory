#!/usr/bin/env python3
"""Vẽ mọi hình của game từ các symbol SVG trong art_source.html (cần Playwright + Chromium)."""
import json, re, sys, os
from pathlib import Path
from playwright.sync_api import sync_playwright
H=Path(__file__).resolve().parent; A=H.parent/'Resources/Assets.xcassets'
DEFS=re.search(r'<!--DEFS-->(.*?)<!--/DEFS-->',(H/'art_source.html').read_text(),re.S).group(1)
def u(i,x,y,w,h): return f'<use href="#{i}" x="{x}" y="{y}" width="{w}" height="{h}"/>'
SZ={'hero':(80,100),'sham':(80,100),'run':(80,100),'tower':(100,130),'fence':(130,70),'fire':(120,120),'wood':(90,60),'wreck':(120,74),'tree':(80,110)}
def c(i,cx,by,s): W,Hh=SZ[i]; return u(i,cx-W*s/2,by-Hh*s,W*s,Hh*s)
M=12 # lề quanh sprite để nét và tay không bị cắt
S={}
for k,(w,h) in SZ.items(): S[k]=(w+2*M,h+2*M,u(k,M,M,w,h),3)
crack='<path d="M{0} {1}l10 12-9 9 11 13M{2} {3}l-8 11 10 8-6 11" stroke-width="3.5"/>'
S['tower_hurt']=(124,154,u('tower',M,M,100,130)+crack.format(40,54,84,52)+'<path d="M30 30l16-8 5 14z" fill="#22326e"/>',3)
S['fence_hurt']=(154,94,u('fence',M,M,130,70)+crack.format(52,30,108,28)+'<path d="M20 60l22-10" stroke="#fffdf5" stroke-width="6"/>',3)
S['rubble']=(154,94,'<path d="M20 74l54-18M40 78l70-8M84 62l44 14M58 58l30 18" stroke-width="13"/><path d="M20 74l54-18M40 78l70-8M84 62l44 14M58 58l30 18" stroke-width="7" stroke="#c98d4f"/><path d="M34 82q8-10 17 0zM96 84q8-10 17 0z" fill="#b8c2cb"/>',3)
S['logs']=(144,144,'<g transform="translate(12 12)"><path d="M18 104l84-20M18 84l84 20" stroke-width="15"/><path d="M18 104l84-20M18 84l84 20" stroke-width="9" stroke="#7a5a45"/><path d="M50 70q-12-16 0-32t-2-30M74 72q12-16 0-28t4-28" stroke="#6d7896" stroke-width="5"/></g>',3)
S['gear']=(40,40,'<circle cx="20" cy="20" r="12" fill="#b8c2cb"/><circle cx="20" cy="20" r="4.5" fill="#fffdf5"/><path d="M20 8V3M20 37v-5M8 20H3M37 20h-5M12 12L8 8M32 32l-4-4M28 12l4-4M8 32l4-4"/>',3)
S['slot']=(112,74,'<path d="M6 6h100v62H6z" fill="#fffdf5" fill-opacity=".75" stroke-dasharray="9 8"/><path d="M44 37h24M56 25v24" stroke-width="5"/>',3)
S['slot_on']=(112,74,'<path d="M6 6h100v62H6z" fill="#ffd25e" stroke-dasharray="9 8" stroke-width="4"/><path d="M44 37h24M56 25v24" stroke-width="5"/>',3)
S['boom']=(44,44,'<path d="M22 4v36M4 22h36M9 9l26 26M35 9L9 35" stroke="#ffb01f" stroke-width="5"/><circle cx="22" cy="22" r="6" fill="#fffdf5" stroke="#f5832a"/>',3)
S['swing']=(60,34,'<path d="M6 28Q30-8 54 26" stroke-width="11"/><path d="M6 28Q30-8 54 26" stroke="#fffdf5" stroke-width="6"/>',3)
# nền: dựng ở 440x956, kéo giãn theo cùng phép đổi toạ độ của luật chơi
def ground():
    w,h=440,956;m=220;y2=530;fy=700;o=f'<path d="M0 0H{w}V{h}H0z" fill="#cfe3a6" stroke="none"/><path d="M272 0H440V956H352q-60-478-80-956z" fill="url(#hat)" stroke="none"/>'
    o+=f'<path d="M90 -10V{y2}Q90 660 200 720L240 690Q158 610 158 {y2}V-10z" fill="#efdcae" stroke="#c9a766"/><path d="M350 -10V{y2}Q350 660 240 720L200 690Q282 610 282 {y2}V-10z" fill="#efdcae" stroke="#c9a766"/>'
    o+='<ellipse cx="220" cy="700" rx="119" ry="66" fill="#efdcae" stroke="#c9a766"/>'
    for x,y in((.5,.27),(.04,.55),(.95,.6),(.5,.47),(.07,.86),(.92,.9),(.4,.88)):
        X,Y=x*w,y*h;o+=f'<path d="M{X-8:.0f} {Y:.0f}q2-8 0-12M{X:.0f} {Y:.0f}q0-10 3-15M{X+8:.0f} {Y:.0f}q0-7 4-10" stroke="#6f9a54"/>'
    return o+c('tree',28,300,.8)+c('tree',418,430,.75)
S['ground']=(440,956,ground(),3)
S['paper']=(440,956,'<path d="M0 0H440V956H0z" fill="#fbf9f0" stroke="none"/><path d="M0 0H440V956H0z" fill="url(#grid)" stroke="none"/>',2)
src=(H/'art_source.html').read_text(); body=src.split('<!--/DEFS-->')[1].split('</svg>')[0].replace('></path>','/>').replace('></circle>','/>').replace('></use>','/>')
S['home_bg']=(440,956,'<path d="M0 0H440V956H0z" fill="#fbf9f0" stroke="none"/>'+body,3)
star='<path d="M96 300l8 18 19 2-14 13 4 19-17-10-17 10 4-19-14-13 19-2zM220 262l10 23 25 3-19 17 6 25-22-13-22 13 6-25-19-17 25-3zM344 300l8 18 19 2-14 13 4 19-17-10-17 10 4-19-14-13 19-2z" fill="#ffd25e"/>'
hill='<path d="M-10 480q110-50 230-24t230-20v540H-10z" fill="{}"/>'
S['win_bg']=(440,956,S['paper'][2]+hill.format('#cfe3a6')+'<path d="M250 460q110 10 200-24v540H300q-60-260-50-516z" fill="url(#hat)" stroke="none"/>'+c('tree',40,520,1)+c('tree',404,510,1)+c('tower',74,600,1.1)+c('tower',366,600,1.1)+c('fire',232,624,1.3)+c('hero',138,634,1)+star,3)
S['lose_bg']=(440,956,'<path d="M0 0H440V956H0z" fill="#b9c4e2" stroke="none"/><path d="M0 0H440V956H0z" fill="url(#grid)" stroke="none"/><circle cx="350" cy="300" r="38" fill="#fffdf5"/>'+hill.format('#93ab8e')+c('tree',40,520,1)+c('tree',404,510,1)+c('sham',86,620,1.15)+c('sham',364,620,1.05)+c('run',300,540,.8)+'<g transform="translate(0 -34)"><path d="M160 640l124-28M160 612l124 28" stroke-width="20"/><path d="M160 640l124-28M160 612l124 28" stroke-width="13" stroke="#7a5a45"/><path d="M206 596q-14-20 0-38t-2-40M238 598q14-18 0-34t4-34" stroke="#6d7896" stroke-width="6"/></g>',3)
ICON='<path d="M-9 -9H521V521H-9z" fill="#7fb2e5" stroke="none"/><path d="M-20 330q150-60 280-26t272-30v258H-20z" fill="#cfe3a6" stroke-width="8"/><path d="M290 310q120 10 242-36v258H330q-40-100-40-222z" fill="url(#hat)" stroke="none"/>'+u('sham',196,36,330,412)+u('fire',14,196,290,290)
def main():
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome') if os.path.exists('/usr/bin/google-chrome') else p.chromium.launch()
        def shot(w,h,svg,sc,out,clear=True):
            pg=b.new_page(viewport={'width':w,'height':h},device_scale_factor=sc)
            pg.set_content(f'<style>body{{margin:0;background:transparent}}svg{{display:block}}</style><svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" fill="none" stroke="#22326e" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{DEFS}{svg}</svg>')
            pg.screenshot(path=str(out),omit_background=clear);pg.close()
        for k,(w,h,svg,sc) in S.items():
            d=A/f'{k}.imageset';d.mkdir(parents=True,exist_ok=True);shot(w,h,svg,sc,d/f'{k}.png')
            (d/'Contents.json').write_text(json.dumps({"images":[{"idiom":"universal","filename":f"{k}.png","scale":f"{sc}x"}],"info":{"author":"xcode","version":1}}))
        d=A/'AppIcon.appiconset';d.mkdir(parents=True,exist_ok=True);shot(512,512,ICON,2,d/'icon.png',False)
        (d/'Contents.json').write_text(json.dumps({"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}))
        b.close()
    from PIL import Image
    f=A/'AppIcon.appiconset/icon.png';Image.open(f).convert('RGB').save(f)
    (A/'Contents.json').write_text('{"info":{"author":"xcode","version":1}}')
    for n,(r,g,bb) in {'LaunchBG':(.984,.976,.941),'AccentColor':(.133,.196,.431)}.items():
        d=A/f'{n}.colorset';d.mkdir(exist_ok=True);(d/'Contents.json').write_text(json.dumps({"colors":[{"idiom":"universal","color":{"color-space":"srgb","components":{"alpha":"1.000","red":str(r),"green":str(g),"blue":str(bb)}}}],"info":{"author":"xcode","version":1}}))
main()
