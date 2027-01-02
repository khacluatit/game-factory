"""python3 bridge.py <three/build> <ảnh.png> <#z,pitch,dist,yaw,x> [causat.bin]: chụp thử, có tên tệp thì gói cảnh ra đó."""
import asyncio,base64,sys,os,http.server,threading,functools
from playwright.async_api import async_playwright
D=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); THREE,OUT,VIEW=sys.argv[1:4]; BIN=sys.argv[4] if len(sys.argv)>4 else None
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Q,directory=D)); threading.Thread(target=srv.serve_forever,daemon=True).start()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
        for k,v in enumerate(VIEW.split('/')):
            pg=await b.new_page(viewport={'width':390,'height':844}); pg.on('pageerror',lambda e:print('LỖI',e))
            await pg.route('**/cdn.jsdelivr.net/**',lambda r:r.fulfill(body=open(THREE+'/'+r.request.url.split('/')[-1]).read(),content_type='text/javascript',headers={'access-control-allow-origin':'*'}))
            await pg.goto(f'http://127.0.0.1:{srv.server_port}/scene3d/bridge.html{v}'); await pg.wait_for_function('window.ok',timeout=120000); await pg.screenshot(path=OUT.replace('.png',f'{k}.png')); print(await pg.evaluate('info'))
            if BIN and k==0: d=base64.b64decode(await pg.evaluate('bake()')); open(BIN,'wb').write(d); print(len(d))
            await pg.close()
asyncio.run(main())
