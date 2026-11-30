"""Build transport previews from local TaxiPathNode and TransportAnimation DB2 exports."""
import json
import math
from pathlib import Path

# Path IDs are client identifiers. Stops are named in route order.
routes = {
    241: ("ship", "Ratchet / Booty Bay", [1413, 1434]),
    285: ("zeppelin", "Grom'gol / Orgrimmar", [1434, 1411]),
    292: ("ship", "Menethil / Theramore", [1437, 1445]),
    293: ("ship", "Rut'theran / Auberdine", [1438, 1439]),
    295: ("ship", "Menethil / Auberdine", [1437, 1439]),
    301: ("zeppelin", "Grom'gol / Undercity", [1434, 1420]),
    302: ("zeppelin", "Orgrimmar / Undercity", [1411, 1420]),
    303: ("ship", "Feathermoon", [1444, 1444, 1444]),
    11167: ("ship", "Menethil / Southshore / Auberdine", [1437, 1424, 1439]),
    11391: ("ship", "Tanaris / Riverglades", [1446, 2548]),
    11398: ("zeppelin", "Dalaran / Zephras", [1416, 2521]),
    11457: ("zeppelin", "Mulgore / Zephras", [1412, 2521]),
    11616: ("ship", "Auberdine / Stormwind", [1439, 1453]),
}

def ground(rows):
    start = next(i for i, r in enumerate(rows) if r["Delay"])
    rows = rows[start:] + rows[:start]
    points, gates, docks = [], [], []
    stops = [i for i, row in enumerate(rows) if row["Delay"]]
    elapsed = 0
    for index, first in enumerate(stops):
        last = stops[(index + 1) % len(stops)]
        leg = rows[first:last + 1] if last > first else rows[first:] + rows[:last + 1]
        def point(row):
            return [elapsed, row["ContinentID"], *row["Loc"][:2]]
        docks.append([elapsed, leg[0]["Delay"], len(points) + 1])
        points.append(point(leg[0]))
        elapsed += leg[0]["Delay"]
        points.append(point(leg[0]))
        lengths = [math.dist(a["Loc"], b["Loc"]) if a["ContinentID"] == b["ContinentID"] and not a["Flags"] & 1 and math.dist(a["Loc"], b["Loc"]) < 3000 else 0
                   for a,b in zip(leg,leg[1:])]
        total, covered = sum(lengths), 0
        # Preliminary motion profile. Stop times come directly from the client;
        # the runtime recalibrates the clock using observed checkpoint crossings.
        def travel(distance):
            speed, accel = 30, 1
            ramp = min(total / 2, speed ** 2 / (2 * accel))
            peak = math.sqrt(2 * accel * ramp)
            def first_half(x):
                return math.sqrt(2*x/accel) if x <= ramp else peak/accel + (x-ramp)/peak
            if total == 0: return 0
            return first_half(distance) if distance <= total/2 else 2*first_half(total/2)-first_half(max(0,total-distance))
        for row, length in zip(leg[1:], lengths):
            before = travel(covered)
            elapsed += travel(covered+length)-before
            covered += length
            if length > 65:
                gates.append(len(points)+1)
            points.append(point(row))
    return points, gates, docks, elapsed

def emit(out, key, kind, label, points, gates, docks, period, zones):
    def value(a):
        if isinstance(a,list): return "{"+",".join(map(value,a))+"}"
        return f"{a:.3f}".rstrip("0").rstrip(".") if isinstance(a,float) else str(a)
    out.append(f'    [{key}]={{kind="{kind}",name="{label}",period={value(period)},')
    out.append("        stops="+value(docks)+",zones="+value(zones)+",gates="+value(gates)+",points={")
    out.extend("            "+value(row)+"," for row in points)
    out.append("        }},")

def build():
    out=['local _, Maps = ...','Maps.transportCatalog = {}']
    for product, flavor in [('wowf','forever'),('wow_classic_era','era')]:
        root=Path('artifacts/transit-'+product)
        paths=json.loads((root/'TaxiPathNode.json').read_text())
        animations=json.loads((root/'TransportAnimation.json').read_text())
        out.append('Maps.transportCatalog.'+flavor+'={')
        for id,(kind,label,zones) in routes.items():
            if flavor=='forever' and id==295: continue
            rows=sorted((r for r in paths if r['PathID']==id),key=lambda r:r['NodeIndex'])
            if rows:
                points,gates,docks,period=ground(rows)
                assert len(zones)==len(docks)
                emit(out,id,kind,label,points,gates,docks,period,zones)
        # Independent rail clocks; both use the native 143333 ms animation cycle.
        for lane in (1,2):
            rows=sorted((r for r in animations if r['TransportID']==176080),key=lambda r:r['TimeIndex'])
            points=[[r['TimeIndex']/1000,369,0,abs(r['Pos'][1])-11.4] for r in rows]
            stops=[[a[0],b[0]-a[0],i+1] for i,(a,b) in enumerate(zip(points,points[1:])) if b[0]-a[0]>5 and abs(b[3]-a[3])<1]
            gates=[i+2 for i,(a,b) in enumerate(zip(points,points[1:])) if abs(b[3]-a[3])>35]
            assert len(stops)==2
            emit(out,lane,'tram','Tram '+str(lane),points,gates,stops,points[-1][0],[1453,1455])
        out.append('}')
    Path('PatchToolsMaps/TransportCatalog.lua').write_text('\n'.join(out)+'\n',encoding='utf-8')
if __name__=='__main__': build()
