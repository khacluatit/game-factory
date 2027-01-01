"""Chạy index.html#still bằng Chromium rồi ghi cảnh ra Resources/phonui.bin. Cần playwright và node_modules/three."""
import asyncio,base64,sys,os,http.server,threading,functools
from playwright.async_api import async_playwright
D=os.path.dirname(os.path.abspath(__file__)); OUT=sys.argv[1]; THREE=sys.argv[2]
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Q,directory=D)); threading.Thread(target=srv.serve_forever,daemon=True).start()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']); pg=await b.new_page(viewport={'width':300,'height':300}); pg.on('pageerror',lambda e:print(e))
        async def rt(r):
            u=r.request.url
            if 'cdn.jsdelivr' in u: await r.fulfill(body=open(THREE+'/'+u.split('/')[-1]).read(),content_type='text/javascript',headers={'access-control-allow-origin':'*'})
            elif 'googleapis' in u: await r.fulfill(body='',content_type='text/css')
            else: await r.continue_()
        await pg.route('**/*',rt); await pg.goto(f'http://127.0.0.1:{srv.server_port}/index.html#still'); await pg.wait_for_function('window.bake',timeout=90000)
        d=base64.b64decode(await pg.evaluate('bake()')); open(OUT,'wb').write(d); print(len(d))
asyncio.run(main())
