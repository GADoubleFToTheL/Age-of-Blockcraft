import sys
from PIL import Image
out,cols,*fs=sys.argv[1:]; cols=int(cols)
ims=[Image.open(f).convert('RGB') for f in fs]; w,h=ims[0].size
o=Image.new('RGB',(w*cols,h*((len(ims)+cols-1)//cols)))
for i,m in enumerate(ims): o.paste(m,((i%cols)*w,(i//cols)*h))
o.save(out); print(o.size)
