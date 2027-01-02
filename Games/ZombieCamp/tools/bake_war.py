"""Bộ tiếng 0.9.1 (doanh trại và trận): thêm vào bộ cũ, không xóa tệp nào. Chạy từ thư mục chứa raw9/."""
import sys,os,subprocess,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bake_audio as b
b.P.clear();T=b.T;R=b.R
t=lambda n,db,f=None,th=.05,tail=.15:b.take(n,T(n,1,2,3),db,f,th,tail,'raw9')
t('truck_go',-21,7000);t('clash',-22,7500);t('hero_cut',-14);t('pot_boom',-13.5);t('war_cheer',-16.5,8000,.05,.25);t('drill',-21,7500)
t('build_done',-16);t('rush',-20);t('loot_tick',-25,8000);t('summon',-19,None,.04,.03);t('reveal',-13.5,None,.04,.3)
for n,L in b.P.items():
    for i,x in enumerate(L):b.wr(f'{b.O}{n}_{i+1}.wav',x)
    print(n,[(round(len(x)/R,2),round(b.loud(x),1),round(abs(x).max(),2),'đỉnh@%.2f'%(abs(x).argmax()/R)) for x in L])
# Nền lặp: nối thêm 1,5 giây đầu để lớp Loop chồng mép. Chọn bản đều tiếng nhất.
def loop(n,rms):
    best=None
    for i in (1,2,3):
        x=b.rd(f'raw9/{n}_{i}.mp3',2);m=x.mean(1);w=R//2;e=np.array([20*np.log10(np.sqrt((m[j:j+w]**2).mean())+1e-9) for j in range(0,len(m)-w,w)])
        print(n,i,'dài %.2f'%(len(m)/R),'lệch %.1f'%e.std(),'mép %.1f'%abs(e[0]-e[-1]))
        if best is None or e.std()<best[0]:best=(e.std(),x)
    x=best[1];x=x*rms/np.sqrt((x**2).mean());d=len(x)/R;x=np.concatenate([x,x[:int(1.5*R)]]);x=np.clip(x,-.95,.95)
    subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ac','2','-ar',str(R),'-i','-','-c:a','aac','-b:a','80k',f'{b.O}{n}.m4a'],input=(x*32767).astype('<i2').tobytes(),check=True);print(n,'độ dài lặp',round(d,2))
ref=lambda n:np.sqrt((b.rd(f'{b.O}{n}.m4a',2)**2).mean())
print({n:round(ref(n),4) for n in('amb_fire','amb_day','amb_night','amb_woods')})
loop('amb_base',ref('amb_day'));loop('amb_fight',ref('amb_day')*1.2)
