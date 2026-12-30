import subprocess,numpy as np,glob,os,sys
O='/home/claude/game-factory/Games/ZombieCamp/Resources/Audio/';os.makedirs(O,exist_ok=True)
def rd(f,ch=1,r=44100):return np.frombuffer(subprocess.run(['ffmpeg','-v','quiet','-i',f,'-ac',str(ch),'-ar',str(r),'-f','s16le','-'],capture_output=True).stdout,'<i2').reshape(-1,ch)/32768
def wr(f,x,ch,r,args):subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ac',str(ch),'-ar',str(r),'-i','-']+args+[f],input=(np.clip(x,-1,1)*32767).astype('<i2').tobytes(),check=True)
SRC={'shot':'shotb','thud':'thudb'}
# mức to mong muốn: trung bình bình phương ở đoạn 60 ms to nhất
LV=dict(tap=.10,wood=.16,iron=.13,food=.15,hammer=.20,built=.22,upgrade=.22,shot=.13,hit=.22,defeat=.18,reward=.18,unlock=.20,log_throw=.18,fire_burst=.28,groan_far=.14,groan=.16,dawn=.12,run_steps=.12,tu_point=.18,tu_happy=.18,tu_wow=.18,tu_hello=.20,thud=.17,crash=.25,fire_hurt=.22,card=.14,star=.20,map=.14)
R=32000;tot=0
for n,lv in LV.items():
    fs=sorted(glob.glob(f'raw/{SRC.get(n,n)}_*.mp3'));c=[]
    for f in fs:
        x=rd(f,1,R)[:,0].copy();pk=abs(x).max()
        if pk<.012:continue
        a=abs(x)>pk*(.04 if n in('unlock','dawn','groan_far','map','run_steps','fire_burst','log_throw') else .07);i=max(0,np.argmax(a)-int(.004*R));e=len(x)-np.argmax(a[::-1]);e=min(len(x),e+int(.12*R));x=x[i:e]
        k=int(.06*R);m=np.sqrt(np.convolve(x**2,np.ones(k)/k,'same').max());g=min(lv/m,40);x=x*g;pk=abs(x).max()
        if pk>.95:x=np.tanh(x/.95*1.0)*.95 if pk<2.5 else np.tanh(x/pk*2.5)*.95
        fo=min(int(.1*R),len(x)//3);x[-fo:]*=np.linspace(1,0,fo)**1.5;x[:60]*=np.linspace(0,1,60);c.append((pk/g,f,x))
    c=sorted(c,key=lambda t:-t[0])[:3]
    for j,(p,f,x) in enumerate(c):wr(f'{O}{n}_{j+1}.wav',x,1,R,[]);tot+=len(x)*2
    print(n,[(os.path.basename(f),round(p,3),round(len(x)/R,2)) for p,f,x in c])
F=1.5
for n,a,L in(('m_night',13.93,41.143),('m_camp',6.97,60.0),('m_battle',9.4,43.52)):
    x=rd(f'raw/{n}_1.mp3',2);y=x[int(a*44100):int((a+L+F)*44100)];y=y*(.13/np.sqrt((y**2).mean()));print(n,len(y)/44100,abs(y).max());wr(f'{O}{n}.m4a',y,2,44100,['-c:a','aac','-b:a','128k'])
x=rd('raw/m_win_1.mp3',2);y=x*(.15/np.sqrt((x**2).mean()));wr(O+'m_win.m4a',y,2,44100,['-c:a','aac','-b:a','128k'])
for n,L,lv in(('amb_fire',12.5,.02),('amb_night',16.5,.045),('amb_day',16.5,.045)):
    f=max(glob.glob(f'raw/{n}_*.mp3'),key=lambda f:abs(rd(f)).max());x=rd(f,2);y=x[:int((L+F)*44100)];y=y*lv/np.sqrt((y**2).mean());pk=abs(y).max();y=np.tanh(y/.5)*.5 if pk>.9 else y;print(n,os.path.basename(f),round(pk,2),len(y)/44100);wr(f'{O}{n}.m4a',y,2,44100,['-c:a','aac','-b:a','96k'])
print('sfx',tot//1024,'KB');subprocess.run(['du','-sh',O])
