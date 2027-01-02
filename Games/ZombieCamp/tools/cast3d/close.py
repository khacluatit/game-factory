"""python3 close.py <three/build> <ảnh.png> c0,c1,c2[/độ mịn]: soi gần, kèm tranh gốc ở hàng trên."""
import asyncio,sys,os,http.server,threading,functools,io
from playwright.async_api import async_playwright
from PIL import Image
D=os.path.dirname(os.path.abspath(__file__)); THREE,OUT,WHO=sys.argv[1:4]
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Q,directory=D)); threading.Thread(target=srv.serve_forever,daemon=True).start()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']); pg=await b.new_page(viewport={'width':1900,'height':760}); pg.on('pageerror',lambda e:print('LỖI',e))
        await pg.route('**/cdn.jsdelivr.net/**',lambda r:r.fulfill(body=open(THREE+'/'+r.request.url.split('/')[-1]).read(),content_type='text/javascript',headers={'access-control-allow-origin':'*'}))
        await pg.goto(f'http://127.0.0.1:{srv.server_port}/close.html#{WHO}'); await pg.wait_for_function('window.ok',timeout=90000); im=Image.open(io.BytesIO(await pg.screenshot())).convert('RGB')
    L=WHO.split('/')[0].split(','); w=1900//len(L); s=Image.new('RGB',(1900,760+330),'#dfe6cf'); s.paste(im,(0,330))
    for i,x in enumerate(L):
        n={'m':'hero_idle1','c0':'tu_walk2','c12':'robot'}.get(x,'p_'+x[1:]); f=D+f'/../../Resources/Assets.xcassets/{n}.imageset/{n}.png'
        if os.path.exists(f): a=Image.open(f).convert('RGBA'); a.thumbnail((w-20,320)); s.paste(a,(i*w+(w-a.width)//2,5),a)
    s.save(OUT)
asyncio.run(main())
