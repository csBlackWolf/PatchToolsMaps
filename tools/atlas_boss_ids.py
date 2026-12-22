"""Refresh the numeric Atlas marker -> ATT NPC crosswalk in AtlasPanel.lua."""
from pathlib import Path
import re
import sys

def mappings(path):
    result = {}
    key = None
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        section = re.match(r"\s*((?:CL|CF)_\w+)\s*=\s*{", line)
        if section:
            key = section[1]
        if not key or not line.lstrip().startswith("{"):
            continue
        row = re.search(r'get(Creature|Boss)Name\("[^"]+"(?:,\s*(\d+))?\).*?,\s*(\d+)\s*}', line)
        if not row:
            continue
        ref = int(row[3])
        # BossName with a journal ID refers to an encounter, encoded negative.
        npc = int(row[2]) if row[1] == "Creature" and row[2] else None
        if row[1] == "Boss":
            npc = -int(row[2]) if row[2] else ref
        if npc:
            ids = result.setdefault(key, {})
            if ids.setdefault(ref, npc) != npc:
                ids[ref] = None
    return {key: {k: v for k, v in ids.items() if v} for key, ids in result.items()}

def build(folder):
    era, forever = [mappings(folder / f"Data-Classic{v}.lua") for v in ("Era", "Forever")]
    lines = ["local bossIDs={"]
    for key in sorted(era.keys() | forever.keys()):
        def table(ids):
            return "{" + ",".join(f"[{k}]={v}" for k,v in sorted(ids.items())) + "}"
        data = table(era.get(key) or forever[key])
        if key in era and key in forever and era[key] != forever[key]:
            data = "PatchTools.isForever and " + table(forever[key]) + " or " + data
        lines.append(f"    {key}={data},")
    lines.append("}")
    return "\n".join(lines)

if __name__ == "__main__":
    path = Path(__file__).resolve().parents[1] / "AtlasPanel.lua"
    text = path.read_text(encoding="utf-8")
    start = text.index("local bossIDs={")
    end = text.index("\n}", start) + 2
    path.write_bytes((text[:start] + build(Path(sys.argv[1])) + text[end:]).encode())
