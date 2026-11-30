"""Generate instance and battleground catalogs from each installed client's extracted files."""
import json
from pathlib import Path
from build_places import place

BASE = Path("artifacts/terrain-prototype")
OUTPUT = Path("PatchToolsMaps/InstanceCatalog.lua")


def emit(out, target, bounds, tiles, fields=""):
    limits = ",".join(f"{key}={value:.9f}" for key, value in bounds.items())
    out.append(f"{target}={{{fields}bounds={{{limits}}},tiles={{")
    for tile in tiles:
        fields = []
        for key, value in tile.items():
            if isinstance(value, list):
                value = "{" + ",".join(f"{v:.9f}" for v in value) + "}"
            fields.append(f"{key}={value}")
        out.append("    {" + ",".join(fields) + "},")
    out.append("}}")


def generate():
    out = ["local _, Maps = ...", "-- Native client texture references and world coordinates."]
    for client, product in (("forever", "wowf"), ("era", "wow_classic_era")):
        folder = BASE / ("dungeon-" + product)
        indexed = json.loads((folder / "adt.json").read_text())
        regions = json.loads((folder / "UiMapAssignment.json").read_text())
        for region in regions:
            map_id = region["UiMapID"]
            if map_id not in (1459, 1460, 1461):
                continue
            south, east, _, north, west, _ = region["Region"]
            size = 1600 / 3
            tiles = [t for t in indexed[str(region["MapID"])]
                     if (32-t["x"])*size > east and (31-t["x"])*size < west
                     and (32-t["y"])*size > south and (31-t["y"])*size < north]
            assert tiles
            emit(out, f"Maps.terrainCatalog.{client}.maps[{map_id}]",
                 dict(north=north, south=south, west=west, east=east), tiles)
        lines = (folder / "tiles.csv").read_text().splitlines()
        for instance, (root, basename) in json.loads((folder / "dungeons.json").read_text()).items():
            placement = None
            if instance == "3065":
                (placement,) = json.loads((folder / "hall-objects.json").read_text())
                assert placement[0] == root
            data = place(folder, folder / f"{root}.bin", lines, basename, placement=placement)
            rotation = "" if placement else "quarterTurn=true,"
            emit(out, f"Maps.placeCatalog.{client}[{instance}]", data["bounds"], data["tiles"],
                 f"worldMapID={instance},{rotation}")
    OUTPUT.write_text("\n".join(out) + "\n", encoding="utf-8")


if __name__ == "__main__":
    generate()
