#!/usr/bin/env python3
# schneiden.py <ziel.mp4>: hängt die Szenen aus $T/film/roh/ mit kurzen Überblendungen zusammen und legt Musik aus dem Spiel darunter.
# Nur den Ton rechnen und messen: NURTON=1 (dann ist das Ziel eine .wav). Schneller, größere Datei: PRESET=veryfast
import subprocess,sys,json,os
V=(os.environ.get('AOB_ARBEIT') or os.environ.get('TMPDIR','/tmp')+'/aob')+'/film/'; M=os.path.dirname(os.path.abspath(__file__))+'/../../assets/music/'
SZENEN=['start','wald','karte','rundgang','kampf','nacht_karte','nacht_fuss','portal']
UEB=0.4                                   # Länge der Überblendung in Sekunden
MUSIK=[('town_theme',0.0,'start',-16.0),('final_battle',0.0,'kampf',-13.0),('field_of_dreams',0.0,'nacht_karte',-4.0)]   # Stück, ab Sekunde, ab Szene, Dezibel
def bilder(n): return int(subprocess.check_output(['ffprobe','-v','error','-count_packets','-select_streams','v','-show_entries','stream=nb_read_packets','-of','csv=p=0',V+'roh/'+n+'.avi']).split()[0].strip(b','))
S=[s for s in SZENEN if os.path.exists(V+'roh/'+s+'.avi')]; L=[bilder(s)/30 for s in S]; A=[sum(L[:i])-i*UEB for i in range(len(S))]; ges=A[-1]+L[-1]
for s,a,l in zip(S,A,L): print('%5.1f s  %-12s %.1f s'%(a,s,l))
print('gesamt %.2f s'%ges)
ein=[]; f=[]; g=[]   # f = Ton, g = Bild
for i,s in enumerate(S):
	ein+=['-i',V+'roh/'+s+'.avi']
	g.append(f'[{i}:v]scale=1920:1080:in_range=full:in_color_matrix=bt601:out_range=tv:out_color_matrix=bt709,format=yuv420p,setrange=tv,setsar=1,fps=30,settb=1/30,setpts=N[v{i}]')
	f.append(f'[{i}:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,apad,atrim=0:{L[i]:.6f},asetpts=N/SR/TB[a{i}]')
v,a='v0','a0'
for i in range(1,len(S)):
	g.append(f'[{v}][v{i}]xfade=transition=fade:duration={UEB}:offset={A[i]:.6f}[x{i}]'); v=f'x{i}'
	f.append(f'[{a}][a{i}]acrossfade=d={UEB}:c1=qsin:c2=qsin[y{i}]'); a=f'y{i}'
g.append(f'[{v}]fade=t=out:st={ges-0.9:.3f}:d=0.9[bild]')
m=[]; stuecke=[x for x in MUSIK if x[2] in S]
for k,(name,ab,szene,db) in enumerate(stuecke):
	n=len(S)+k; ein+=['-i',M+name+'.ogg']; von=max(0.0,A[S.index(szene)]-0.3); bis=A[S.index(stuecke[k+1][2])]+1.2 if k+1<len(stuecke) else ges
	d=bis-von; f.append(f'[{n}:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,atrim={ab}:{ab+d:.3f},asetpts=N/SR/TB,volume={db}dB,afade=t=in:st=0:d={0.05 if k==0 else 0.8},afade=t=out:st={d-1.4:.3f}:d=1.4,adelay={int(von*1000)}:all=1[m{k}]'); m.append(f'[m{k}]')
if m: f.append(f"[{a}]{''.join(m)}amix=inputs={len(m)+1}:normalize=0:duration=first[mix]"); a='mix'
f.append(f'[{a}]acompressor=threshold=-20dB:ratio=2:attack=10:release=200,afade=t=out:st={ges-1.2:.3f}:d=1.2[ton]')
kette=';'.join(f)
r=subprocess.run(['ffmpeg','-hide_banner','-nostats']+ein+['-filter_complex',kette+';[ton]loudnorm=I=-17:TP=-2:LRA=11:print_format=json[t]','-map','[t]','-f','null','-'],capture_output=True,text=True)
if r.returncode: sys.exit(r.stderr[-1500:])
j=json.loads(r.stderr[r.stderr.rindex('{'):r.stderr.rindex('}')+1]); print('gemessen',j['input_i'],'LUFS, Spitze',j['input_tp'])
ln=f"loudnorm=I=-17:TP=-2:LRA=11:measured_I={j['input_i']}:measured_TP={j['input_tp']}:measured_LRA={j['input_lra']}:measured_thresh={j['input_thresh']}:offset={j['target_offset']}:linear=true,aresample=48000,alimiter=limit=0.79:attack=2:release=60:level=false"
if os.environ.get('NURTON'):
	subprocess.run(['ffmpeg','-hide_banner','-v','error','-y']+ein+['-filter_complex',kette+f';[ton]{ln}[t]','-map','[t]','-t','%.3f'%ges,sys.argv[1]],check=True); sys.exit()
subprocess.run(['ffmpeg','-hide_banner','-v','error','-y']+ein+['-filter_complex',';'.join(g)+';'+kette+f';[ton]{ln}[t]','-map','[bild]','-map','[t]','-t','%.3f'%ges,'-c:v','libx264','-preset',os.environ.get('PRESET','slow'),'-crf','20','-maxrate','7M','-bufsize','14M','-profile:v','high','-pix_fmt','yuv420p','-color_range','tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','192k','-movflags','+faststart',sys.argv[1]],check=True)
