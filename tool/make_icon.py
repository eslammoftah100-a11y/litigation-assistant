import sys
from PIL import Image, ImageDraw
S=1024
img=Image.new('RGBA',(S,S),(0,0,0,0))
d=ImageDraw.Draw(img)
d.rounded_rectangle([40,40,S-40,S-40],radius=200,fill=(22,24,29,255),outline=(201,162,75,255),width=18)
gold=(214,176,92,255)
w=34
cx=S//2
d.line([(cx,230),(cx,770)],fill=gold,width=w)           # العمود
d.ellipse([cx-40,190,cx+40,270],fill=gold)               # الرأس
d.line([(250,330),(S-250,330)],fill=gold,width=w)        # العارضة
d.rounded_rectangle([cx-170,760,cx+170,810],radius=20,fill=gold)  # القاعدة
for x in (250,S-250):
    d.line([(x,330),(x-95,560)],fill=gold,width=14)
    d.line([(x,330),(x+95,560)],fill=gold,width=14)
    d.chord([x-130,470,x+130,650],start=0,end=180,fill=gold)
img.save(sys.argv[1]+'.png')
img.save(sys.argv[1]+'.ico',sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
