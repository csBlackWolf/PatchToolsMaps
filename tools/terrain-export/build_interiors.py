"""Build native WMO minimap quads from local root MOGI, ADT MODF and BLP inputs.
No textures are copied into the addon. The probe output and listfile are local
extraction inputs. Current scope: Ironforge / Undercity, main city floor only.
"""
import argparse,json,math,re,struct
from pathlib import Path

def chunks(data):
    pos=0
    while pos+8<=len(data):
        name=data[pos:pos+4][::-1].decode(); length=struct.unpack_from('<I',data,pos+4)[0]
        if length<0 or pos+8+length>len(data):raise ValueError('Invalid chunk')
        yield name,data[pos+8:pos+8+length];pos+=8+length

def build(folder,listfile,assignments,roots):
    maps={}
    for mapid,rootid,basename in roots:
        root=dict(chunks((folder/f'{rootid}.wmo').read_bytes()))
        groups=[struct.unpack_from('<I6fi',root['MOGI'],p) for p in range(0,len(root['MOGI']),32)]
        placements=[]
        for adt in folder.glob('adt*.bin'):
            data=dict(chunks(adt.read_bytes())).get('MODF',b'')
            for p in range(0,len(data),64):
                r=struct.unpack_from('<II12f4H',data,p)
                if r[0]==rootid:placements.append(r)
        assert placements and all(r==placements[0] for r in placements)
        place=placements[0]; assert place[5]==0 and place[7]==0
        # WMO (x,y,z) -> ADT (x,z,-y); ADT yaw is model yaw - 90.
        theta=math.radians(place[6]-90);c,s=math.cos(theta),math.sin(theta)
        north,west=51200/3-place[4],51200/3-place[2]
        region=next(r['Region'] for r in assignments if r['UiMapID']==mapid)
        def point(x,y):
            n=north+s*x+c*y;w=west-c*x+s*y
            return [(region[4]-w)/(region[4]-region[1]),(region[3]-n)/(region[3]-region[0])]
        entries={}
        for line in sorted(set(listfile)):
            fdid,name=line.split(';',1)
            match=re.search(r'/'+basename+r'_(\d{3})_(\d{2})_(\d{2})\.blp$',name)
            if not match or not name.startswith('world/minimaps/wmo/') or not (folder/(fdid+'.blp')).is_file():continue
            g,x,y=map(int,match.groups())
            if g>=len(groups):continue
            flags,x0,y0,z0,x1,y1,z1,_=groups[g]
            # Exclude Old Ironforge and the above-ground Lordaeron floor.
            if (mapid==1455 and z1< -20) or (mapid==1458 and z0> -50):continue
            width,height=struct.unpack_from('<II',(folder/(fdid+'.blp')).read_bytes(),12)
            entries.setdefault(g,[]).append(dict(id=int(fdid),x=x,y=y,width=width,height=height))
        tiles=[]
        for g,images in sorted(entries.items()):
            _,x0,y0,z0,x1,y1,z1,_=groups[g]
            # Native group minimaps have two pixels per local world unit;
            # the final texture is power-of-two padded, not stretched to MOGI.
            for t in sorted(images,key=lambda t:(t['y'],t['x'])):
                lx=x0+t['x']*128;rx=min(x1,lx+t['width']/2)
                ly=y0+t['y']*128;ry=min(y1,ly+t['height']/2)
                if rx<=lx or ry<=ly:continue
                uv=[0,(rx-lx)*2/t['width'],1-(ry-ly)*2/t['height'],1]
                quad=point(lx,ry)+point(lx,ly)+point(rx,ry)+point(rx,ly)
                if max(quad[::2])<=0 or min(quad[::2])>=1 or max(quad[1::2])<=0 or min(quad[1::2])>=1:continue
                tiles.append(dict(id=t['id'],quad=quad,group=g,uv=uv))
        assert tiles,mapid
        maps[mapid]=dict(interior=True,bounds=dict(north=region[3],south=region[0],west=region[4],east=region[1]),tiles=tiles)
    return maps

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('workspace',type=Path);args=parser.parse_args();base=args.workspace/'artifacts/terrain-prototype'
    listfile=(base/'interior-listfile.csv').read_text().splitlines()
    out=['local _, Maps = ...','-- Native WMO minimap quads; client imagery is referenced by ID only.']
    for client,roots in [('forever',[(1455,7801267,'20884'),(1458,7675285,'20736')]),('era',[(1455,113992,'ironforge'),(1458,114612,'undercity')])]:
        assignments=json.loads((base/('UiMapAssignment.json' if client=='forever' else 'era-db/UiMapAssignment.json')).read_text())
        maps=build(base/('interior-'+client),listfile,assignments,roots)
        (base/('interior-'+client)/'quads.json').write_text(json.dumps(maps,indent=2))
        for id,data in maps.items():
            b=data['bounds'];out.append('Maps.terrainCatalog.%s.maps[%d]={interior=true,bounds={north=%.9f,south=%.9f,west=%.9f,east=%.9f},tiles={'%(client,id,b['north'],b['south'],b['west'],b['east']))
            for t in data['tiles']:out.append('    {id=%d,quad={%s},uv={%s}},'%(t['id'],','.join('%.9f'%v for v in t['quad']),','.join('%.9f'%v for v in t['uv'])))
            out.append('}}');print(client,id,'tiles',len(data['tiles']))
    (args.workspace/'PatchToolsMaps/InteriorCatalog.lua').write_text('\n'.join(out)+'\n')
