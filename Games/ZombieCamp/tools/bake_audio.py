"""Bộ tiếng 0.7: chọn bản tốt, cắt, cân độ to theo tai nghe, làm nhạc hiệu đúng tông (Rê Mi Sol La, hợp cả nhạc trại Sol trưởng lẫn nhạc trận Rê)."""
import subprocess,numpy as np,glob,os
from scipy.signal import butter,sosfilt,resample_poly,fftconvolve
O='/home/claude/game-factory/Games/ZombieCamp/Resources/Audio/';R=32000;rng=np.random.default_rng(7)
def rd(f,ch=1,r=R):return np.frombuffer(subprocess.run(['ffmpeg','-v','quiet','-i',f,'-ac',str(ch),'-ar',str(r),'-f','f32le','-'],capture_output=True).stdout,'<f4').reshape(-1,ch).astype(float).squeeze()
def wr(f,x):subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ac','1','-ar',str(R),'-i','-',f],input=(np.clip(x,-1,1)*32767).astype('<i2').tobytes(),check=True)
HP=butter(2,90,'high',fs=R,output='sos');SH=butter(1,1500,'high',fs=R,output='sos')
def loud(x):
    y=sosfilt(HP,x);y=y+.58*sosfilt(SH,y);k=min(len(y),int(.1*R));return 10*np.log10(np.convolve(y**2,np.ones(k)/k,'full').max()+1e-12)
def fit(x,db):
    x=x*10**((db-loud(x))/20);p=abs(x).max()
    if p>.9:x=np.where(abs(x)>.6,np.sign(x)*(.6+.35*np.tanh((abs(x)-.6)/.35)),x)
    return x
def trim(x,th=.05,tail=.12):
    k=160;e=np.sqrt(np.convolve(x**2,np.ones(k)/k,'same'));on=np.where(e>e.max()*th)[0];i=max(0,on[0]-int(.004*R));j=min(len(x),on[-1]+int(tail*R));x=x[i:j].copy()
    f=min(int(.09*R),len(x)//3);x[-f:]*=np.linspace(1,0,f)**1.6;a=min(48,len(x)//8);x[:a]*=np.linspace(0,1,a);return x
def lp(x,f):return sosfilt(butter(2,f,'low',fs=R,output='sos'),x)
def pit(x,k):return np.interp(np.arange(0,len(x)-1,k),np.arange(len(x)),x)
P={}
def take(n,src,db,f=None,th=.05,tail=.12,raw='raw7'):
    out=[]
    for s in src:
        s,k=s if isinstance(s,tuple) else (s,1);x=rd(f'{raw}/{s}.mp3');x=pit(x,k) if k!=1 else x;x=lp(x,f) if f else x;out.append(fit(trim(x,th,tail),db))
    P[n]=out
T=lambda n,*k:[f'{n}_{i}' if not isinstance(i,tuple) else (f'{n}_{i[0]}',i[1]) for i in k]
take('hit',T('hit',1,2,4,3),-15,7500);take('ko',T('ko',1,2,3,4),-12.5,8000);take('swing',T('swing',1,3,4),-25);take('shot',T('shot',2,4,3),-23.5,6000)
take('pebble',T('pebble',4,(4,.9),(4,1.12)),-28);take('step',T('step',1,2,3),-35,4500,.2,.06);take('rise',T('rise',1,2,3),-24,5500,.12,.1);take('zgroan',T('zgroan',1,3,4),-25,5000)
take('wave',T('wave',3,4,1),-15);take('bhit',T('bhit',1,2,3),-21);take('crack',T('crack',1,3,4),-20,7500);take('collapse',T('collapse',2,3,4),-14,8000)
take('build',T('build',1,3,4),-17);take('mend',T('mend',2,3),-20,7000);take('ui_tap',T('ui_tap',4,(4,1.05),(4,.95)),-26);take('ui_main',T('ui_main',2,3,4),-21.5)
take('ui_open',T('ui_open',1,2,4),-26,7000,.12,.05);take('ui_close',T('ui_close',2,3,4),-27,6500,.1);take('ui_no',T('ui_no',2,3),-22);take('wood',T('wood',1,3,4),-20)
take('iron',T('iron',1,3,4),-23,7000);take('cheer',T('cheer',2,3,4),-20,8000,.06,.2);take('radio',T('radio',2,4),-23,5000,.01,.2);take('tick',T('tick',1,2),-26,7500);take('pop',T('pop',1,2),-22);take('chest',T('chest',1,2,3),-19,7000)
for n,db,f in(('fire_burst',-13,None),('log_throw',-17,None),('groan_far',-20,None),('run_steps',-26,5000),('tu_point',-21,None),('tu_happy',-21,None),('tu_wow',-21,None),('tu_hello',-19,None),('fire_hurt',-15,7000),('card',-24,7000),('map',-23,6500),('food',-23,None),('dawn',-20,None)):take(n,T(n,1,2,3),db,f,.04,.15,'raw')
# Nhạc hiệu: mõ gỗ và kalimba
N={n:440*2**((m-69)/12) for n,m in dict(D3=50,G3=55,A3=57,D4=62,E4=64,G4=67,A4=69,B4=71,D5=74,E5=76,G5=79,A5=81,B5=83,D6=86,E6=88).items()}
ir=rng.standard_normal(int(.9*R))*np.exp(-np.arange(int(.9*R))/R/.2);ir=lp(ir,3800);ir/=np.sqrt((ir**2).sum())
def tone(f,d,v=1,kind='mb'):
    t=np.arange(int(d*R))/R
    if kind=='mb':x=np.sin(2*np.pi*f*t)*np.exp(-t/.42)+.3*np.sin(2*np.pi*f*3.98*t)*np.exp(-t/.07)+.08*np.sin(2*np.pi*f*9.6*t)*np.exp(-t/.02)
    else:x=np.sin(2*np.pi*f*t)*np.exp(-t/.7)+.22*np.sin(2*np.pi*f*2.0*t)*np.exp(-t/.35)+.1*np.sin(2*np.pi*f*5.4*t)*np.exp(-t/.05)
    c=lp(rng.standard_normal(len(t))*np.exp(-t/.006),2600)*.25;x=(x+c)*v;x[:40]*=np.linspace(0,1,40);return x
def seq(L,d,wet=.16,extra=()):
    X=np.zeros(int(d*R))
    for at,n,v,k in L:
        i=int(at*R);y=tone(N[n],min(1.6,d-at),v,k);X[i:i+len(y)]+=y[:len(X)-i]
    for at,y in extra:i=int(at*R);y=y[:len(X)-i];X[i:i+len(y)]+=y
    w=fftconvolve(X,ir)[:len(X)];X=X+w*wet*np.sqrt((X**2).mean())/np.sqrt((w**2).mean()+1e-12)*3;X[-int(.25*R):]*=np.linspace(1,0,int(.25*R))**1.5;return X
m,k='mb','ka'
S={'reward':(-20.5,[[(0,'A4',.8,m),(.08,'D5',1,m),(.08,'D4',.4,k)],[(0,'G4',.8,m),(.08,'D5',1,m),(.08,'G3',.5,k)],[(0,'A4',.8,m),(.08,'E5',1,m),(.08,'A3',.5,k)]],.9),
'star1':(-19.5,[[(0,'D5',1,m),(0,'D4',.5,k)]],.8),'star2':(-19,[[(0,'G5',1,m),(0,'G4',.5,k)]],.8),'star3':(-17.5,[[(0,'A5',.8,m),(.09,'D6',1,m),(.09,'D5',.6,k),(.09,'G4',.5,k),(.2,'E6',.35,k)]],1.4),
'unlock':(-18.5,[[(0,'D4',.8,m),(.1,'G4',.85,m),(.2,'A4',.9,m),(.32,'D5',1,m),(.32,'G4',.5,k),(.32,'D4',.6,k),(.5,'E5',.4,k),(.62,'A5',.3,k)],[(0,'G4',.8,m),(.1,'A4',.85,m),(.2,'D5',.9,m),(.32,'G5',1,m),(.32,'D5',.5,k),(.32,'G3',.7,k),(.5,'A5',.35,k),(.62,'D6',.3,k)]],1.8),
'upgrade':(-17,[[(0,'G4',.9,m),(0,'G3',.7,k),(.09,'D5',.9,m),(.18,'G5',1,m),(.18,'D5',.6,k),(.18,'G4',.6,k)],[(0,'D4',.9,m),(0,'D3',.8,k),(.09,'A4',.9,m),(.18,'D5',1,m),(.18,'A4',.6,k),(.18,'G5',.35,k)]],1.4),
'task':(-20.5,[[(0,'E5',.8,m),(.09,'A5',1,m),(.09,'A4',.4,k)],[(0,'D5',.8,m),(.09,'G5',1,m),(.09,'G4',.4,k)]],.8),
'lose':(-19,[[(0,'A4',.9,k),(.26,'G4',.9,k),(.52,'E4',.9,k),(.86,'D4',1,k),(.86,'A3',.7,k),(.86,'D3',.6,k)]],2.3),
'gem':(-19,[[(0,'D4',.8,k),(.07,'G4',.8,k),(.14,'A4',.8,k),(.21,'D5',.9,k),(.28,'E5',.9,k),(.35,'G5',1,k),(.46,'D6',.7,m),(.35,'D5',.5,k)]],2.0)}
low=lambda:tone(98,.5,1.4,'mb')
for n,(db,V,d) in S.items():P[n]=[fit(seq(v,d,extra=[(.18,low())] if n=='upgrade' else ()),db) for v in V]
if __name__=='__main__':
    for f in glob.glob(O+'*.wav'):os.remove(f)
    tot=0
    for n,L in P.items():
        for i,x in enumerate(L):wr(f'{O}{n}_{i+1}.wav',x);tot+=len(x)*2
    print(len(P),'nhóm',sum(map(len,P.values())),'tệp',tot//1024,'KB')
    for n,L in P.items():print(n,[(round(len(x)/R,2),round(loud(x),1),round(abs(x).max(),2)) for x in L])
