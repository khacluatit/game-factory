import {chromium} from 'playwright';import http from 'http';import fs from 'fs';
const S='/home/claude/demo/site/',ty={html:'text/html',js:'text/javascript',png:'image/png',jpg:'image/jpeg',bin:'application/octet-stream'};
http.createServer((q,r)=>{const f=S+q.url.slice(1).split('?')[0];if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':ty[f.split('.').pop()]});r.end(fs.readFileSync(f))}).listen(8125);
const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--no-sandbox']});
for(const a of process.argv.slice(2)){const[n,q]=a.split('=>');const p=await b.newPage({viewport:{width:780,height:1688}});p.on('console',m=>m.type()==='error'&&console.log(m.text().slice(0,600)));p.on('pageerror',e=>console.log('ERR',String(e).slice(0,600)));
await p.goto('http://localhost:8125/lab.html?'+q);await p.waitForFunction(()=>window.ok,null,{timeout:90000}).catch(()=>console.log('timeout'));await p.screenshot({path:'/home/claude/ref/'+n+'.png'});await p.close()}
await b.close();process.exit()
