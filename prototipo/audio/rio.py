# ambiente de río de día, remo y chapuzón, sintetizados
import numpy as np, subprocess, sys
sr=44100; r=np.random.default_rng(1806)
def filt(x,lo,hi):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/sr)
    X*=1/(1+(lo/np.maximum(f,1))**4)*1/(1+(f/hi)**4); return np.fft.irfft(X,len(x))
def guardar(n,x,pico):
    x=x/np.abs(x).max()*pico; p=(x.T if x.ndim==2 else x)
    subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(sr),"-ac",str(2 if x.ndim==2 else 1),"-i","-","-c:a","libvorbis","-q:a","4",f"assets/audio/sfx/{n}.ogg"],input=p.astype("f4").tobytes(),check=True)
def gotas(n,cuantas,t0,t1,f0,f1,amp):
    y=np.zeros(n)
    for _ in range(cuantas):
        i=int(r.uniform(t0,t1)*sr); d=r.uniform(.015,.06); m=int(d*sr); t=np.arange(m)/sr; f=r.uniform(f0,f1)
        s=np.sin(2*np.pi*(f*t+f*r.uniform(1,4)*t*t))*np.exp(-t/d*4)*np.minimum(1,t/.002)*amp*r.uniform(.2,1)
        if i+m<n: y[i:i+m]+=s
    return y
# ambiente (24 s, en bucle): olitas que llegan, viento bajo y teros/gaviotas lejanas
n=24*sr; t=np.arange(n)/sr; out=[]
for c in range(2):
    base=filt(r.normal(size=n),250,1500); env=np.zeros(n)
    for k,p in ((3,.0),(4,.35),(7,.6)): env+=np.clip(np.sin(2*np.pi*(k*t/24+p+c*.06)),0,1)**2
    ola=base*env*.5
    viento=filt(r.normal(size=n),60,420)*(1+.4*np.sin(2*np.pi*t/24*2+c))*.55
    x=ola+viento+gotas(n,150,0,23.8,500,1400,.10)
    out.append(x/np.std(x)*.05)
def ave(y,i,tipo,amp,pan):
    if tipo==0:   # gaviota: grito que cae
        for k in range(r.integers(3,6)):
            m=int(.26*sr); q=np.arange(m)/sr; f=1500-900*q/.26+120*np.sin(2*np.pi*28*q)
            s=np.sin(2*np.pi*np.cumsum(f)/sr)+.4*np.sin(4*np.pi*np.cumsum(f)/sr); s*=np.sin(np.pi*q/.26)**.7*amp
            j=i+int(k*.34*sr)
            for c in range(2): y[c][j:j+m]+=s*(pan if c else 1-pan)
    else:         # tero
        for k in range(r.integers(4,8)):
            m=int(.11*sr); q=np.arange(m)/sr; f=1900+700*np.sin(np.pi*q/.11)
            s=np.sign(np.sin(2*np.pi*np.cumsum(f)/sr))*.3+np.sin(2*np.pi*np.cumsum(f)/sr); s*=np.sin(np.pi*q/.11)*amp
            j=i+int(k*.19*sr)
            for c in range(2): y[c][j:j+m]+=s*(pan if c else 1-pan)
for T,k,a,p in ((2.5,0,.022,.2),(8.0,1,.014,.8),(13.2,0,.016,.7),(19.0,1,.010,.3)): ave(out,int(T*sr),k,a,p)
x=np.stack(out); eco=np.zeros_like(x)
for d,g in ((.11,.25),(.19,.18),(.31,.1)): eco+=np.roll(x,int(d*sr),1)*g
guardar("ambiente_rio",x+eco,.45)
# remo: la pala entra, empuja y chorrea
n=int(1.1*sr); t=np.arange(n)/sr
x=filt(r.normal(size=n),300,2600)*np.exp(-((t-.06)/.05)**2)*.8+filt(r.normal(size=n),150,900)*np.exp(-((t-.25)/.16)**2)*.7
x+=gotas(n,26,.45,1.0,900,2200,.35)+filt(r.normal(size=n),180,520)*np.exp(-((t-.02)/.02)**2)*.8
guardar("remo",x*np.minimum(1,(1.1-t)/.1),.6)
# chapuzón: golpe, columna de agua y gotas que vuelven
n=int(1.3*sr); t=np.arange(n)/sr
x=np.sin(2*np.pi*(150*t+500*t*t))*np.exp(-t/.07)*1.1+filt(r.normal(size=n),300,3500)*np.exp(-t/.16)*np.minimum(1,t/.004)*.8
x+=gotas(n,60,.18,1.0,600,2400,.4)
guardar("chapuzon",x*np.minimum(1,(1.3-t)/.1),.75)
