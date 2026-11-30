"""Generate remotely browsable place maps from locally extracted WMO minimaps."""
import json,struct,math,re
from pathlib import Path
from build_interiors import chunks
base=Path('artifacts/terrain-prototype')

def place(folder,rootfile,lines,basename,groups=None,placement=None):
    root=dict(chunks(rootfile.read_bytes()))
    info=[struct.unpack_from('<I6fi',root['MOGI'],p) for p in range(0,len(root['MOGI']),32)]
    entries=[]
    for line in sorted(set(lines)):
        fdid,name=line.split(';',1);m=re.search(r'/'+basename+r'_(\d{3})_(\d{2})_(\d{2})\.blp$',name)
        file=folder/(fdid+('.blp' if (folder/(fdid+'.blp')).is_file() else '.bin'))
        if not m or not file.is_file():continue
        g,x,y=map(int,m.groups())
        if g>=len(info) or groups is not None and g not in groups:continue
        width,height=struct.unpack_from('<II',file.read_bytes(),12)
        _,x0,y0,z0,x1,y1,z1,_=info[g]
        lx=x0+x*128;rx=min(x1,lx+width/2);ly=y0+y*128;ry=min(y1,ly+height/2)
        if rx<=lx or ry<=ly:continue
        uv=[0,(rx-lx)*2/width,1-(ry-ly)*2/height,1]
        entries.append(dict(id=int(fdid),corners=[(lx,ry),(lx,ly),(rx,ry),(rx,ly)],uv=uv))
    assert entries,basename
    if placement:
        theta=math.radians(placement[6]-90);c,s=math.cos(theta),math.sin(theta)
        def world(x,y):return (51200/3-placement[4]+s*x+c*y,51200/3-placement[2]-c*x+s*y)
    else:
        def world(x,y):return (y,-x)
    points=[world(x,y) for t in entries for x,y in t['corners']]
    north=max(p[0] for p in points)+10;south=min(p[0] for p in points)-10
    west=max(p[1] for p in points)+10;east=min(p[1] for p in points)-10
    # Match our canvas aspect, preserving world-space distance on each axis.
    w,h=west-east,north-south
    if w/h<1.5:pad=(h*1.5-w)/2;west+=pad;east-=pad
    else:pad=(w/1.5-h)/2;north+=pad;south-=pad
    tiles=[]
    for t in entries:
        quad=[]
        for x,y in t['corners']:
            n,w=world(x,y);quad.extend([(west-w)/(west-east),(north-n)/(north-south)])
        tiles.append(dict(id=t['id'],quad=quad,uv=t['uv']))
    return dict(bounds=dict(north=north,south=south,west=west,east=east),tiles=tiles)

if __name__ == '__main__':
    out=['local _, Maps = ...','-- Client-owned WMO imagery: native texture IDs, positions and UVs only.','Maps.placeCatalog={']
    for client,rootid,basename,tramroot,trambase,tramfolder in [('forever',7801267,'20884',7952546,'21075','tram-probe'),('era',113992,'ironforge',108690,'subway','tram-era-probe')]:
        folder=base/('interior-'+client);placements=[]
        for f in folder.glob('adt*.bin'):
            data=dict(chunks(f.read_bytes())).get('MODF',b'')
            for p in range(0,len(data),64):
                r=struct.unpack_from('<II12f4H',data,p)
                if r[0]==rootid:placements.append(r)
        assert placements and all(p==placements[0] for p in placements)
        rootInfo=dict(chunks((folder/f'{rootid}.wmo').read_bytes()))
        lowerGroups={i for i,p in enumerate(range(0,len(rootInfo['MOGI']),32)) if (lambda r:r[6]<-20 or r[3]<-100)(struct.unpack_from('<I6fi',rootInfo['MOGI'],p))}
        old=place(folder,folder/f'{rootid}.wmo',(base/'interior-listfile.csv').read_text().splitlines(),basename,lowerGroups,placements[0]);old['worldMapID']=0
        tramdir=base/tramfolder
        tram=place(tramdir,tramdir/f'{tramroot}.bin',(base/'tram-listfile.csv').read_text().splitlines(),trambase)
        tram['worldMapID']=369
        maps={'oldIronforge':old,'tram':tram}
        (base/f'places-{client}.json').write_text(json.dumps(maps,indent=2))
        out.append(client+'={')
        for key,data in maps.items():
            b=data['bounds'];out.append('%s={worldMapID=%s,bounds={north=%.9f,south=%.9f,west=%.9f,east=%.9f},tiles={'%(key,str(data.get('worldMapID','nil')),b['north'],b['south'],b['west'],b['east']))
            for t in data['tiles']:out.append('{id=%d,quad={%s},uv={%s}},'%(t['id'],','.join('%.9f'%v for v in t['quad']),','.join('%.9f'%v for v in t['uv'])))
            out.append('}},');print(client,key,len(data['tiles']))
        out.append('},')
    out.append('}')
    Path('PatchToolsMaps/PlaceCatalog.lua').write_text('\n'.join(out)+'\n')
