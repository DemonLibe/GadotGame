"""Render the original four-note score and action sounds. Python 3, numpy, scipy, ffmpeg."""
import argparse
import subprocess
from pathlib import Path
import numpy as np
from scipy import signal

SR = 32000
PI = np.pi
R = np.random.default_rng(4808)
DEST = Path(__file__).resolve().parents[2] / "sounds" / "shift"
BEAT = .75
BARS = 16
SIZE = int(SR*BEAT*4*BARS)


def time(sec):
    return np.arange(round(sec*SR)) / SR


def noise(t, lo, hi):
    data = signal.sosfilt(signal.butter(2, [lo, hi], btype="bandpass", fs=SR, output="sos"), R.standard_normal(len(t)))
    return data / max(.001, data.std())


def level(x, peak=.86):
    return x * peak / max(abs(x).max(), .0001)


def encode(path, x, loop=False):
    data = x.copy()
    if not loop:
        for i in [1, -1]:
            end = data[::i][:min(256, len(x)//10)]
            end *= np.linspace(0, 1, len(end)).reshape((-1,)+(1,)*(x.ndim-1))
    codec = ["libmp3lame","-b:a","192k"] if path.suffix==".mp3" else ["libvorbis","-q:a","4"]
    subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),"-ac",str(1 if data.ndim==1 else 2),
                    "-i","-","-c:a",*codec,str(path)], input=data.astype("<f4").tobytes(), check=True)


def sound(name, x, loop=False):
    encode(DEST/(name+".ogg"),level(x),loop)


def ring(t, hz, decay):
    return np.sin(2*PI*hz*t)*np.exp(-t/decay)


def actions():
    for name, a, b, tap in [("tile",120,1800,390),("grit",280,4400,136),("steel",370,2850,525),
                            ("water",620,3600,176),("boards",60,820,215)]:
        for n in range(3):
            t=time(.62)
            rate=R.uniform(.91,1.08)
            out=np.zeros_like(t)
            for delay,gain in [(0,1),(.101+R.uniform(-.026,.018),.55)]:
                u=np.maximum(0,t-delay)
                env=(1-np.exp(-u*1010))*np.exp(-u*26)
                hit=.65*noise(t,65,215)+.6*noise(t,a,b)+.6*np.sin(2*PI*rate*(86*u-0.8*np.exp(-u*38)))
                out+=gain*env*(hit+.65*np.sin(2*PI*tap*rate*u))
            if name=="water":
                out+=noise(t,620,5600)*.62*np.exp(-t*8)*(1-np.exp(-t*38))
                for _ in range(46):
                    u=np.maximum(t-R.uniform(.015,.33),0)
                    out+=.16*np.exp(-u*82)*np.sin(2*PI*(R.uniform(360,2500)*u+R.uniform(900,8100)*u*u))
            if name=="steel":
                for h in [305,506,992,1804,2342]:
                    out+=.34*ring(t,h*rate,.129)
            if name=="boards":
                out+=.27*np.sin(t*2*PI*(346*rate+5*np.sin(t*98)))*np.sin(t*151)*np.exp(-7*t)
            if name=="grit":
                out+=.6*noise(t,1800,7200)*np.exp(-10*t)*np.sin(t*125)**6
            sound(name+str(n),out)
    t=time(.7)
    sound("landing", (1-np.exp(-t*470))*np.exp(-t*11)*(noise(t,55,180)+.27*noise(t,420,2200)+np.sin(2*PI*(66*t-.8*np.exp(-45*t)))))
    sound("footfall", (np.sin(2*PI*(56*t-.87*np.exp(-40*t)))+.6*noise(t,42,154))*np.exp(-10*t)+.21*noise(t,780,2780)*np.exp(-11*abs(t-.19)))
    for name,f in [("north",659),("warning",294),("switch",1230)]:
        x=ring(t,f,.119)+.38*ring(t,f*2.013,.064)+.26*ring(t,f*.5,.086)+.22*noise(t,570,2850)*np.exp(-130*t)
        if name=="warning":
            x+=.71*ring(t,316,.113)
            x+=np.roll(x,int(SR*.095))*.85
        if name=="switch":
            x=x*np.exp(-60*t)+noise(t,960,7600)*np.exp(-145*t)+.75*noise(t,155,650)*np.exp(-140*abs(t-.053))
        sound(name,x)
    t=time(1.15)
    rail=noise(t,770,4400)*np.exp(-110*t)+sum(ring(t,h,d) for h,d in [(288,.061),(667,.095),(941,.18),(2220,.12),(4722,.06)])
    sound("joint",rail+.67*np.roll(rail,int(.086*SR)))
    sound("bolt",sum(ring(t,f,d) for f,d in [(1150,.085),(1895,.19),(3567,.21),(5684,.07)])+.82*noise(t,2200,7400)*np.exp(-83*t))
    sound("brake",(.45*noise(t,300,6200)+np.sin(2*PI*(1320*t-330*t*t)+4*np.sin(t*72))*(.56+.31*np.sin(t*96))
                +.65*np.sin(2*PI*(413*t-95*t*t)))*np.minimum(1,t*20)*np.clip(1-t,0,1)**.69)
    t=time(3)
    rumble=(noise(t,53,308)+.32*noise(t,430,2100)+.34*np.sin(2*PI*82*t))*(.68+.12*np.cos(2*PI*7*t))
    # Crossfade the last second of rolling noise across the start.
    fade=np.linspace(0,PI/2,SR)
    rumble[:SR]=rumble[:SR]*np.sin(fade)+rumble[-SR:]*np.cos(fade)
    sound("rolling",rumble[:-SR],True)


def voice(kind,note,seconds):
    t=time(seconds)
    f=440*2**((note-69)/12)
    tau=2*PI*f*t
    if kind=="felt":
        x=sum(a*np.sin(tau*h)*np.exp(-t/d) for h,a,d in [(1,.81,1.45),(2.001,.27,1),(3.007,.14,.64),(4.03,.095,.35),(7.13,.027,.29)])
        x+=.09*noise(t,240,2100)*np.exp(-67*t)
        attack=.004
    elif kind=="glass":
        x=sum(a*np.sin(tau*h)*np.exp(-t/d) for h,a,d in [(1,.7,1.1),(1.003,.25,1.7),(2.71,.16,1.04),(4.12,.08,.54),(5.4,.043,.6)])
        attack=.011
    elif kind=="bow":
        phase=tau+.17*np.sin(2*PI*4.68*t)+.31*np.sin(2*PI*.29*t)
        x=sum(np.sin(phase*h+R.random())*h**-1.42 for h in range(1,9))+.095*noise(t,300,890)
        x*=.75+.23*np.sin(2*PI*(.29*t+R.random()))
        attack=.88
    elif kind=="pulse":
        x=(np.sin(tau-1.7*np.exp(-t*30))+.68*np.sin(tau*2)+.32*noise(t,71,180))*np.exp(-9*t)
        attack=.005
    else:
        x=(noise(t,330,3720)*.5+np.sin(tau)+.27*np.sin(2.72*tau))*np.exp(-18*t)
        attack=.002
    return x*(1-np.exp(-t/attack))*np.clip((seconds-t)/min(.87,seconds*.3),0,1)


def place(track,start,kind,note,sec,amp,pan):
    x=voice(kind,note,sec)*amp
    start=round(start*BEAT*SR)%SIZE
    stereo=x[:,None]*np.array([np.sqrt(.5-pan*.5),np.sqrt(.5+pan*.5)])
    k=min(len(x),SIZE-start)
    track[start:start+k]+=stereo[:k]
    if k<len(x):
        track[:len(x)-k]+=stereo[k:]


def space(track,wet):
    # Circular convolution retains the tails over the bar line.
    t=time(3.9)
    for i in [0,1]:
        ir=noise(t,170,3800)*np.exp(-1.83*t)*np.clip((t-.026)*61,0,1)
        ir/=np.linalg.norm(ir)
        for delay,vol in [(.084+.012*i,.34),(.156-.022*i,.26),(.375,.16),(.75,.11)]:
            ir[round(SR*delay)]+=vol
        track[:,i]+=wet*np.fft.irfft(np.fft.rfft(track[:,i])*np.fft.rfft(ir,SIZE),SIZE)
    return level(track,.78)


def score():
    # 16 bars at 80 bpm. Three independent layers share the same harmonic clock.
    room,rail,chase=[np.zeros((SIZE,2)) for _ in range(3)]
    for bar,root in enumerate([38,38,34,34,31,31,33,33,38,38,39,39,34,33,38,38]):
        b=4*bar
        if bar%2==0 or bar==13:
            for n,vol,p in [(root,.21,-.19),(root+7,.106,.47),(root+12,.12,-.57)]:
                place(rail,b-.34+R.random()*.42,"bow",n,7.3,vol,p)
            place(room,b,"felt",root+12,5,.36,-.28)
            place(room,b+1.5,"felt",root+19,3.8,.22,-.1)
        for j in [0,1.5,2,3.25]:
            place(chase,b+j,"pulse",root,1,.55 if j==0 else .34,.02)
        for j in range(8):
            place(chase,b+j*.5,"strike",root+24+(7 if j%3==2 else 0),.32,.19 if j%3==0 else .075,(-1)**j*.48)
        if bar%4==3:
            place(rail,b+1.25,"glass",root+36,4,.075,.65)
            place(chase,b+2.5,"bow",root+25,2.4,.22,-.39)
    for offset,phrase in [(0,[74,69,65,64]),(16,[74,69,65,62]),(32,[77,73,69,70]),(48,[74,69,65,62])]:
        for j,n in enumerate(phrase):
            t=offset+[.5,1,2.125,5][j]
            place(room,t,"felt",n,4,.61-j*.064,.24)
            place(room,t+.018,"glass",n+12,3,.12,.43)
            if j==3:
                place(room,t+1.5,"felt",n-12,5,.21,-.51)
                place(rail,t,"bow",n-12,5.6,.105,.23)
    return space(room,.46),space(rail,.52),space(chase,.19)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--listen",type=Path)
    args=parser.parse_args()
    DEST.mkdir(exist_ok=True,parents=True)
    actions()
    home,rail,hunt=score()
    for name,data in zip(("window","depth","pursuit"),(home,rail,hunt)):
        encode(DEST/(name+".ogg"),data,True)
    if args.listen:
        t=time(48)[:,None]
        mix=home*(.77-.54*np.clip((t-11)/9,0,1)+.46*np.clip((t-37)/5,0,1))
        mix+=rail*np.interp(t,[0,9,18,33,41,48],[.2,.26,.74,.57,.41,0])
        mix+=hunt*np.interp(t,[0,21,24,34,36,48],[0,0,.62,.75,0,0])
        mix*=np.clip((48-t)/5,0,1)*np.clip(t/.6,0,1)
        encode(args.listen,level(mix,.88))


if __name__=="__main__":
    main()
