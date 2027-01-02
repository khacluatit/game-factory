"""Xem và gói 13 đồng đội. python3 crew.py <three/build> <ảnh.png> [cast3d.bin]: có tệp bin thì thay các mẫu c0…c12 trong đó."""
import asyncio,base64,sys,os,http.server,threading,functools,struct
from playwright.async_api import async_playwright
D=os.path.dirname(os.path.abspath(__file__)); THREE,OUT=sys.argv[1:3]; BIN=sys.argv[3] if len(sys.argv)>3 else None
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Q,directory=D)); threading.Thread(target=srv.serve_forever,daemon=True).start()
def merge(p,new,n):
    d=open(p,'rb').read(); assert struct.unpack_from('<I',d)[0]==0x4433435a; c=struct.unpack_from('<I',d,4)[0]; o=8; keep=[]
    for _ in range(c):
        s=o; name=d[o:o+16].split(b'\0')[0].decode(); j,v,i=struct.unpack_from('<3i',d,o+16); o+=28+j*16+v*44+i*4
        if not (name[0]=='c' and name[1:].isdigit()): keep.append(d[s:o])
    open(p,'wb').write(struct.pack('<II',0x4433435a,len(keep)+n)+b''.join(keep)+new); print(len(keep)+n,'mẫu',os.path.getsize(p))
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']); pg=await b.new_page(viewport={'width':1900,'height':1080}); pg.on('pageerror',lambda e:print('LỖI',e)); pg.on('console',lambda m:print(m.text[:400]) if m.type in('error','warning') else None)
        async def rt(r): await r.fulfill(body=open(THREE+'/'+r.request.url.split('/')[-1]).read(),content_type='text/javascript',headers={'access-control-allow-origin':'*'})
        await pg.route('**/cdn.jsdelivr.net/**',rt); await pg.goto(f'http://127.0.0.1:{srv.server_port}/crew.html'+('#low' if BIN else os.environ.get('VIEW',''))); await pg.wait_for_function('window.ok',timeout=90000); await pg.screenshot(path=OUT); print(await pg.evaluate('info'))
        if BIN: r=await pg.evaluate('pack()'); print(r['info']); merge(BIN,base64.b64decode(r['bin']),r['n'])
asyncio.run(main())
