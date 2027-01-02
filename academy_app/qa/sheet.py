import sys,glob
from PIL import Image
fs=[f for f in sorted(glob.glob(sys.argv[1]))][int(sys.argv[2]):int(sys.argv[3])]
w,h=300,533; c=int(sys.argv[5]) if len(sys.argv)>5 else 6
r=-(-len(fs)//c); o=Image.new('RGB',(c*(w+6),r*(h+6)),'red')
for i,f in enumerate(fs): o.paste(Image.open(f).convert('RGB').resize((w,h)),((i%c)*(w+6),(i//c)*(h+6)))
o.save(sys.argv[4])
