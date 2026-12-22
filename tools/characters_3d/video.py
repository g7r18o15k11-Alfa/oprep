import subprocess,glob,wave,numpy as np
from PIL import Image,ImageDraw,ImageFont
FD='../../app/assets/fonts/'; ft=lambda s,w='ExtraBold':ImageFont.truetype(FD+f'Mukta-{w}.ttf',s)
W,H,FPS=1080,1920,30
def rec(g,i): return Image.frombuffer('RGBA',(720,1280),open(f'/tmp/rec/{g}/{i:04d}.rgba','rb').read()).convert('RGB')
def chip(text,sub=None):
    f=ft(56);g=ft(36,'SemiBold'); w=int(max(f.getlength(text),g.getlength(sub or '')))+90; h=170 if sub else 110; im=Image.new('RGBA',(w,h)); d=ImageDraw.Draw(im); c=26
    d.polygon([(c,0),(w,0),(w-c,h),(0,h)],fill=(13,17,34,240)); d.line([(c,3),(w-3,3)],fill=(255,194,26,255),width=6); d.line([(4,h-3),(w-c,h-3)],fill=(255,194,26,255),width=6); d.text((w/2,58 if sub else h/2),text,font=f,anchor='mm',fill=(255,214,80)); 
    if sub: d.text((w/2,122),sub,font=g,anchor='mm',fill='white')
    return im
def put(fr,ch,y,k,n):
    a=min(1,k/6,(n-k)/6); 
    if a<=0: return
    c=ch.copy(); c.putalpha(ch.getchannel('A').point(lambda v:int(v*a))); fr.paste(c,((W-c.width)//2,int(y-(1-a)*30)),c)
sr=44100; aud=np.zeros(sr*70,np.float32); n=0
def sfx(name,t,vol=.8):
    w=wave.open(f'/tmp/rec/{name}.wav'); x=np.frombuffer(w.readframes(w.getnframes()),np.int16).astype(np.float32)/32768; x=x.reshape(-1,w.getnchannels()).mean(1); r=w.getframerate(); x=np.interp(np.arange(int(len(x)*sr/r))*r/sr,np.arange(len(x)),x); i=int(t*sr); aud[i:i+len(x)]+=x*vol
ff=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-c:v','libx264','-preset','veryfast','-crf','19','-pix_fmt','yuv420p','/tmp/v.mp4'],stdin=subprocess.PIPE)
def wm(size,al):
    f=ft(size); w=int(f.getlength('ALFA ACADEMY'))+20; im=Image.new('RGBA',(w,size*2)); ImageDraw.Draw(im).text((w/2,size),'ALFA ACADEMY',font=f,anchor='mm',fill=(255,255,255,al),stroke_width=2,stroke_fill=(0,0,0,al//3)); return im
WM=wm(104,58); WY=760
def emit(im):
    global n; im.paste(WM,((W-WM.width)//2,WY),WM); ff.stdin.write(im.tobytes()); n+=1
big=lambda im:im.resize((W,H),Image.BICUBIC)
# 1. before | after
old=Image.open('/tmp/before.png').convert('RGB').crop((0,0,506,900)).resize((540,960),Image.LANCZOS); base=Image.new('RGB',(W,H),(13,19,48)); d=ImageDraw.Draw(base)
d.text((W/2,210),'OPrep के खेल',font=ft(96),anchor='mm',fill='white'); d.text((W/2,325),'अब 3D पात्रों के साथ',font=ft(80),anchor='mm',fill=(255,204,51)); base.paste(old,(0,480)); d.text((270,1520),'पहले',font=ft(84),anchor='mm',fill=(150,160,190)); d.text((810,1520),'अब',font=ft(84),anchor='mm',fill=(255,204,51)); d.text((W/2,1700),'नमूना · ऐप में अभी नहीं गया',font=ft(46,'SemiBold'),anchor='mm',fill=(170,180,210))
for k in range(75): fr=base.copy(); fr.paste(rec('dash',4+k%70).resize((540,960),Image.LANCZOS),(540,480)); ImageDraw.Draw(fr).line([(540,480),(540,1440)],fill=(255,204,51),width=6); emit(fr)
def game(g,segs,ch,cy=330,cn=54):
    global WY
    ev=[l.split() for l in open(f'/tmp/rec/{g}.sfx')]; first=n
    for a,b in segs:
        t0=n/FPS
        for t,s in ev:
            if a<=float(t)*FPS<b: sfx(s,t0+float(t)-a/FPS)
        for i in range(a,b):
            fr=big(rec(g,i)); k=n-first; WY=(1560 if k<cn else 500) if g=='battle' else 760
            if k<cn: put(fr,ch,cy,k,cn)
            emit(fr)
ev=[(float(l.split()[0]),l.split()[1]) for l in open('/tmp/rec/dash.sfx')]; f=lambda s,j=0:int([t for t,x in ev if x==s][j]*FPS)
game('dash',[(f('tick')-78,f('jump')+50),(f('tick',1)-40,f('stumble')+62)],chip('गणित दौड़','सही जवाब = छलाँग, ग़लत = ठोकर'),cn=66)
N=len(glob.glob('/tmp/rec/battle/*')); game('battle',[(8,N-34)],chip('योद्धा बनाम राक्षस','सही = तलवार का वार, ग़लत = राक्षस का पंजा'),cy=450)
# 3. guruji
WY=400
bg=Image.new('RGB',(W,H)); px=np.linspace(0,1,H)[:,None]; A=np.array([18,30,62]);B=np.array([44,26,70]); arr=np.repeat((A*(1-px)+B*px)[:,None,:],W,1); yy,xx=np.mgrid[0:H,0:W]; gl=np.exp(-(((xx-540)/430)**2+((yy-960)/520)**2)); bg=Image.fromarray((np.clip(arr+gl[...,None]*np.array([52,58,66]),0,255)).astype(np.uint8)); d=ImageDraw.Draw(bg); d.text((W/2,170),'गुरुजी',font=ft(130),anchor='mm',fill=(255,204,51)); d.text((W/2,280),'पहला रूप',font=ft(54,'SemiBold'),anchor='mm',fill='white')
caps=[(0,1.0,'पलक झपकाते हैं'),(1.0,3.15,'जहाँ छुओ, उधर देखते हैं'),(3.15,5.0,'सोचते हैं…'),(5.0,6.9,'शाबाश!'),(6.9,9.2,'पढ़ाई छूटी तो टोकते हैं')]; chips=[chip(c[2]) for c in caps]; G=[Image.open(p).convert('RGBA').resize((1080,1260),Image.LANCZOS) for p in sorted(glob.glob('fr/guru/*.png'))]
for k in range(294):
    t=k/FPS; g=G[min(int(t*12),len(G)-1)]; fr=bg.copy(); fr.paste(g,(0,H-1260-160),g); ImageDraw.Draw(fr).rectangle((0,H-160,W,H),fill=(13,17,34))
    for (a,b,_),c in zip(caps,chips):
        if a<=t<b: put(fr,c,H-134,(t-a)*FPS,(b-a)*FPS)
    emit(fr)
ff.stdin.close(); ff.wait(); x=np.clip(aud[:int(n/FPS*sr)]*.9,-1,1); w=wave.open('/tmp/a.wav','wb'); w.setnchannels(1);w.setsampwidth(2);w.setframerate(sr);w.writeframes((x*32767).astype(np.int16).tobytes());w.close()
subprocess.run('ffmpeg -v error -y -i /tmp/v.mp4 -i /tmp/a.wav -c:v copy -c:a aac -b:a 128k -movflags +faststart /tmp/demo.mp4',shell=True,check=True); print(n/FPS)
