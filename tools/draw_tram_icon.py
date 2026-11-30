"""Draw the original PTM tram symbol; no third-party image assets."""
from pathlib import Path
from PIL import Image, ImageDraw
scale=4
im=Image.new('RGBA',(64*scale,64*scale))
d=ImageDraw.Draw(im)
def poly(points,fill):d.polygon([(x*scale,y*scale) for x,y in points],fill=fill)
def line(points,fill,width):d.line([(x*scale,y*scale) for x,y in points],fill=fill,width=width*scale)
def box(rect,fill,r=0):
    rect=tuple(v*scale for v in rect)
    if r:d.rounded_rectangle(rect,radius=r*scale,fill=fill)
    else:d.rectangle(rect,fill=fill)
# Dark silhouettes keep the small symbol legible over parchment and terrain.
for y,w in [(49,14),(55,19),(61,24)]:line([(32-w,y),(32+w,y)],'#18171b',5)
line([(24,44),(12,63)],'#18171b',7);line([(40,44),(52,63)],'#18171b',7)
for y,w in [(49,14),(55,19),(61,24)]:line([(32-w,y),(32+w,y)],'#d3b775',2)
line([(24,44),(12,63)],'#f1d9a3',3);line([(40,44),(52,63)],'#f1d9a3',3)
box((10,3,54,48),'#151820',9);box((13,5,51,46),'#f3d795',7)
box((17,8,47,43),'#456879',5)
box((21,10,43,14),'#fff0c2',2)
box((18,17,46,31),'#111c29',2);box((21,19,43,28),'#99dce9',1)
line([(32,18),(32,30)],'#273d4a',2)
box((18,34,25,39),'#fff3b7',2);box((39,34,46,39),'#fff3b7',2)
box((25,39,39,43),'#202837',1)
box((17,45,24,50),'#171b23',2);box((40,45,47,50),'#171b23',2)
im=im.resize((64,64),Image.Resampling.LANCZOS)
root=Path(__file__).resolve().parents[1]
(root/'Media').mkdir(exist_ok=True)
im.save(root/'Media/Tram.tga',compression=None)
im.save(root.parent/'artifacts/terrain-prototype/tram-icon-preview.png')
