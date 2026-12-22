# Terrain view prototype

The current alpha for Classic Era and Forever is `0.4.0-alpha.1`.
With PatchTools installed, open the world map and hover a transport stop.
Ride a ship, zeppelin or tram through a route checkpoint, then compare the
arrival estimate with a second client running the same alpha on the same realm
and game flavor. Use `/ptmaps transport` to see how many routes have recent
observations. The Detailed map options control transport pins and time sharing.

Open the map quick menu or use `/ptmaps report` for a manual snapshot without
enabling collection. It checks up to 100 recent BugGrabber records for this
session and reports only known file locations or matching aura signatures.
Optional recording adds combat and map visibility counts at error time.
Fault prompts work without recording for local BugGrabber errors and native
blocked/forbidden actions. Each distinct identifier prompts once per session
(up to 12), grouped with a five-minute cooldown and deferred during combat.
Performance and travel reminders still require recording. No automatic uploads.

To refresh printed marker centers after Atlas updates, run
`python tools/atlas_centers.py "<path to Atlas_ClassicWoW>"` with Pillow.
The generator reads both Classic data files and 512px BLP images offline.
Review reported fallbacks and the generated AtlasCenters.lua diff. Dynamic
markers and unknown coordinates retain the default button center. No Atlas
images are packaged. The initial calibration uses module 1.55.00.

In .36 open the quick menu, then Instances > All instances & filters.
Cycle continent, level and group size independently. Level ranges overlap the
selected bracket. The list includes registered Classic instance maps, excluding
approach maps. The existing entrance shortcuts remain a subset of this list.
Toggle Legend to give the diagram more space. Hover a row or map marker to
highlight matching entries where Atlas supplies coordinates. Click a mapped
boss outside combat to view direct drops from All The Things in the sidebar.
Click the URL to copy the version-specific Wowhead NPC link with Ctrl+C.
Use tools/atlas_boss_ids.py with the Atlas_ClassicWoW/Data directory to refresh
the numeric mapping after Atlas updates. Test the Hall of Thanes in Forever
and the Stockade in both clients, including missing ATT data.

Dungeon diagrams (.35) use registered Atlas maps only. Recommended for Era
and Forever: [Atlas](https://www.curseforge.com/wow/addons/atlas) with
[Atlas Kalimdor & Eastern Kingdoms](https://www.curseforge.com/wow/addons/atlas-classicwow).
The Hall of Thanes requires Forever data (module v1.53.04 or newer).
Atlas (fork) project 1115649 uses bundled image paths. Its v3.16.3 Forever
package loads Era data, so the Hall and Forever Ragefire are unavailable.
AtlasLoot is not required. Dungeon entrances remain visible without diagrams.
The tram retains its own map. Only calibrated maps show live player positions.

In .33 a gold anchor, windsock tower and clock station are fixed stops.
Ships, airships and locomotives represent estimated positions only. The tram
timer remains experimental. Dungeon markers skip the dormant approach views.

In .34 compatible MapUtils observations take priority for 30 minutes when
sync is enabled. No layer is available. The split Feathermoon stop is excluded.
A separate opt-in shares only observed arrivals in the MapUtils channel after
a checkpoint and two seconds stationary at a platform. No forwarding, queries
or replies. At most one announcement per route per ten minutes. When MapUtils
is loaded it handles its own announcements.

Diagnostics are disabled by default. A local chat link opens the report and
the GitHub issue URL. No automatic uploads. Errors from BugGrabber are reduced
to source file and line. The reminder waits for combat to end, at most once
per day after a new fault, round trip or 10,000 samples. The report includes
round trips from local arrivals at the same stop within 75–125% of the current
period. Raw timestamps are session-only. Marking a report as submitted retires
the displayed trip batch. Pool by client and route using total seconds divided
by total sample count. Do not mix in predicted or received times.

Open the header quick menu and select Terrain details, or enter
`/ptmaps terrain`. Zoom in: the parchment remains unchanged through Blizzard's native maximum zoom.
Above that maximum, terrain fades in gradually and becomes fully visible at
1.5 times the native maximum (roughly two additional wheel steps). Zoom out to return to the parchment.
The switch is off by default and is saved separately from the existing options.
Map options now have General / Detailed map tabs. Details can be off, always
visible at every zoom level, or blended in above a configurable threshold
(25–350% of the native maximum, default 100%). The fade spans another 50
percentage points. These modes apply to the movable modern map window.
The quick menu preserves the selected on-mode and threshold when toggling off/on.

General options also include following the player's zone (on by default).
Only an open map displaying the previous player zone follows a zone change;
deliberately browsing another map is preserved. Same-map subzones are ignored.
Combat changes are deferred and re-check the current location/window at combat
end; closing the map, disabling the option or browsing elsewhere cancels them.

The prototype covers 44 mainland zone and outdoor city maps in Kalimdor and
Eastern Kingdoms in both clients (UiMapIDs 1411–1458, excluding the continent
views 1414/1415 and indoor cities Ironforge 1455/Undercity 1458).
Ironforge (1455) and Undercity (1458) additionally use their main-floor WMO
minimaps in both clients. Dun Morogh and Tirisfal retain outdoor imagery.
Interior tiles use native MOGI bounds and MODF placement/yaw, including padding
UVs and rotated quads. A clipped passive frame contains them inside the map.
Old Ironforge and the above-ground Lordaeron floor are excluded from these city maps.
The lower Ironforge rooms are now available separately through the place browser.
Forever also includes Hyjal (2482), Isle of Zephras (2521/2665),
Darkspear Islands (2524), Riverlands (2548) and Shen'dralas (2652).
Zephras and Darkspear use their own terrain maps, 2991 and 2997;
the remaining zones use Azeroth/Kalimdor tiles. All additional zones present
in the installed 1.60.1.70938 UiMap table are covered, including the Darkspear battleground.
Dungeon floors and seamless zone transitions remain future work. Existing map pins remain
on the native canvas. Check their alignment against visible streets, the player
marker, cursor coordinates and quest markers while testing this expanded coverage.

Initial instance investigation: the installed Forever UiMap table has no native
instance map entries, although Map 34 (Stormwind Stockade) has WDT 791060 and
WMO root 108631 with 27 groups and named minimap textures. An instance prototype
therefore needs its own image canvas and local position transform rather than
passing an instance MapID to WorldMapFrame:SetMapID (which expects a UiMapID).
The existing interior quad renderer can be reused; multi-floor selection and
world-map pin compatibility need separate work and live testing.

## Remotely browsable places

The door menu offers Deeprun Tram from supported modern map windows. Old
Ironforge is available only on the Ironforge and Dun Morogh maps, including
their place menus. A small entrance button on Ironforge at 44.0 / 51.9 uses the
location supplied by the user at the High Seat. It opens the lower rooms, not
a dungeon instance. Both clients have independently extracted imagery.

These views have their own clipped image viewport below the toolbar:
wheel zoom (1–4x below Ironforge, 1–16x for the long tram), drag to pan,
Fit map to reset and Back/right-click to return. No synthetic UiMapID is passed
to Blizzard; native map pins and zoom fields are untouched. Browsing a place
also suspends automatic zone following. The view closes on native map changes.
Zoom keeps the cursor's map point stable where image bounds allow it. Panning
is clamped to actual image bounds rather than the padded canvas, and fit zoom
recenters the image. Fit/zoom cancel stale drags, including mouse release
outside the viewport. The Ironforge entrance has no permanent label; its name
appears in the tooltip. The player
arrow uses WorldMapArrow at a stable 32-unit display size and updates facing.

Floor selection is manual. XY can overlap across floors, and the repeated
Ironforge subzone name is not an adequate detector. The diagnostic report now
includes UnitPosition's raw north/west/Z/world values for live verification;
no automatic floor rule relies on an unverified height. A player marker is
shown only when world coordinates are available for the selected place.
The tram currently has no player-position mapping.
The redundant navigation hint/footer has been removed; its space belongs to
the image viewport. Back/Fit controls remain in the toolbar.

Verified naming: the local Forever 1.60.1.70938 deDE AreaTable row 16919
(Map 3065) calls the dungeon `Die Halle der Thanen`.
The exterior room has no separate Old Ironforge AreaTable entry in this client.
Its display name uses `Old Ironforge` / `Altstadt von Eisenschmiede`, matching
Blizzard's [English story](https://worldofwarcraft.blizzard.com/en-gb/media/short-story/quest-for-pandaria-part-2)
and [German translation](https://worldofwarcraft.blizzard.com/de-de/media/short-story/quest-for-pandaria-part-2).
This is a published place name, not a claim that Forever exposes a distinct
subzone label there. The dungeon is also described in Blizzard's
[Forever dungeon overview](https://worldofwarcraft.blizzard.com/en-us/news/24301455/).

Entrance symbols use native atlases verified in the local client tables:
`poi-door` for passages, `dungeon`/`Dungeon` (blue) and `raid`/`Raid` (green).
Direct dungeon/raid markers use 32 display units. Approaches with an intermediate
view combine a 20-unit door with a 20-unit portal badge, offset outward so both
remain recognizable. Continent/world overviews use a smaller 16-unit marker
with a 14-unit badge. The atlas API handles each client's different sheet layout.
No images from a wiki or another addon are shipped. The native door is
available, so a substitute gate or new bitmap is unnecessary.

The confirmed Ironforge entrance is also projected onto Dun Morogh, Eastern
Kingdoms and Azeroth through `C_Map.GetMapRectOnMap`. For Dun Morogh, a missing
or empty sibling rectangle falls back to the verified city and zone world
bounds (both Map 0). The world view can compose city-to-continent and
continent-to-world rectangles. Other unknown projections stay hidden.
The lower Forever view marks the user's reported
portal location with the direct blue dungeon symbol. Era uses a plain passage
symbol and no dungeon portal there. No other dungeon/raid locations or instance
maps have been claimed complete by this symbol update.

On continent/world overviews the Forever marker is a normal dungeon portal,
not a door or an approach badge. Its tooltip names the Hall of Thanes and its
destination is instance Map 3065 via the forthcoming dungeon-map viewer.
Until that viewer exists the overview click is inactive; it never falls back
to opening Old Ironforge. The approach view is restricted to Ironforge/Dun
Morogh. Era shows no Hall of Thanes overview marker because that dungeon is
Forever-only.

After the interior export above, tram extraction and place generation use:

```powershell
dotnet run --project PatchToolsMaps/tools/terrain-export -c Release -- 'D:/World of Warcraft' wowf artifacts/terrain-prototype/tram-probe --tram artifacts/terrain-prototype/tram-listfile.csv
dotnet run --project PatchToolsMaps/tools/terrain-export -c Release -- 'D:/World of Warcraft' wow_classic_era artifacts/terrain-prototype/tram-era-probe --tram artifacts/terrain-prototype/tram-listfile.csv
python PatchToolsMaps/tools/terrain-export/build_places.py
```

The tram listfile may be the full community listfile or a filtered copy with
the native `subway_` and `21075_` WMO minimap filenames. The generator selects
lower Ironforge groups by their bounds, since group indices differ by client.

## Data and coordinates

`TerrainCatalog.lua` holds only FileDataIDs and bounds extracted independently
from the locally installed Forever and Classic Era clients. Images are loaded
from the game itself; no artwork or map data from MapUtils is included.
Map boundaries can differ between clients, so each uses its own
UiMapAssignment region. Tiles come from the Azeroth, Kalimdor, Zephras and Darkspear WDT MAID tables.

The native canvas continues to own navigation, mouse input, panning and pins.
The terrain layer changes imagery only and does not write native zoom fields.
This does not establish combat safety: test entering combat, opening the map,
zooming, changing zones and toggling the quest sidebar in both clients.

## Rebuilding the tile manifest

`tools/terrain-export` reads the installed client's local CASC storage with
TACTSharp. Network fallback is disabled. It validates the BLP headers and writes
tiles for the supported mainland maps to a local output directory for visual inspection.
The exported images are not addon assets and should not be committed or shipped.

Example from the workspace root:

```powershell
$env:MAPEXTRACT_LOCALE='deDE'
dotnet run --project PatchToolsMaps/tools/terrain-export -c Release -- 'D:/World of Warcraft' wowf artifacts/terrain-prototype/forever-expanded artifacts/terrain-prototype/UiMapAssignment.json
```

Use `wow_classic_era` for Era. Bounds are taken from each client's
UiMapAssignment entries for the supported UiMapIDs,
MapID 0 or 1, UiMin 0,0 and UiMax 1,1. Pass the corresponding Era assignment export
as the final argument when extracting Era tiles.
The extraction manifest records the installed version. A future data refresh
must verify the region and tile layout, rather than assuming both clients match.

Binary layout references: [WoWTools minimap extraction](https://github.com/Marlamin/WoWTools.Minimaps)
and [WoWDBDefs UiMapAssignment](https://github.com/wowdev/WoWDBDefs/blob/master/definitions/UiMapAssignment.dbd).

For interiors, export local inputs with the filename-to-ID list from
[wow-listfile](https://github.com/wowdev/wow-listfile/releases):

```powershell
dotnet run --project PatchToolsMaps/tools/terrain-export -c Release -- 'D:/World of Warcraft' wowf artifacts/terrain-prototype/interior-forever --interior artifacts/terrain-prototype/interior-listfile.csv
dotnet run --project PatchToolsMaps/tools/terrain-export -c Release -- 'D:/World of Warcraft' wow_classic_era artifacts/terrain-prototype/interior-era --interior artifacts/terrain-prototype/interior-listfile.csv
python PatchToolsMaps/tools/terrain-export/build_interiors.py .
```

`build_interiors.py` also reads each client's existing UiMapAssignment export.
The listfile only resolves native names; all WMO/ADT/BLP data is read locally.
The generated `InteriorCatalog.lua` contains only identifiers, UVs and coordinates.
WMO axis conversion is documented in [Noggit](https://github.com/wowdev/noggit3/blob/default/src/math/trig.hpp)
and [model bounds conversion](https://github.com/wowdev/noggit3/blob/default/src/noggit/Misc.cpp).

### Tiefenbahn position and automatic selection (.16)

With zone following enabled, opening the map inside world 369 selects the
Tiefenbahn view. Entering it with the current location map open also follows;
closed windows and deliberately browsed maps are preserved. Back stays usable.
Leaving closes an automatically selected tram view. Remote tram browsing stays
manual. Player position comes from UnitPosition, independently of C_Map/TomTom.
The global WMO at origin has raw world XY = negative model XY; our vertical
preview uses (model Y, -model X), so display north/west = (-raw Y, raw X),
and heading gains pi/2. No position is invented when coordinates are unavailable.
The origin handling is documented by the
[TrinityCore extractor](https://github.com/TrinityCore/TrinityCore/blob/3.3.5/src/tools/vmap4_extractor/wmo.cpp)
and world/model conversion in
[ModelInstance](https://github.com/TrinityCore/TrinityCore/blob/3.3.5/src/common/Collision/Models/ModelInstance.cpp).
Automated coverage includes both clients; station alignment, travel and combat
still require the live client test.

### Tiefenbahn entrance/exit markers (.17)

Stormwind and Ironforge city maps have clickable native minecart atlas markers
opening the tram preview. Inside, two door markers open native city maps 1453
and 1455. Tooltips name the destination. Positions use the user's four measured
world-coordinate pairs, with the same tram quarter-turn as the player marker.
Markers keep their display size during zoom and do not appear on continent or
world overviews. Both client atlases contain the minecart (Era uses title case).
Native destination changes requested in combat wait until combat ends; closing
the preview cancels the pending request. These are map navigation links only.

### Transport overview markers (.18)

Tram entrances appear on each city, its surrounding zone (Elwynn / Dun Morogh),
Eastern Kingdoms, and Azeroth. Zone positions use measured world coordinates;
continent/world positions use native city rectangles, with a two-step parent
fallback for the world map. Unrelated zones have no tram markers. Overview
markers are 16 units; local markers are 24 units, independent of canvas zoom.
Tooltips distinguish the city access points. The original PTM front-facing train
and rails symbol is Media/Tram.tga, generated by tools/draw_tram_icon.py (Pillow).
Ship Media with the runtime Lua files. Both client/locale test suites pass;
visual placement on native overview maps still needs live client verification.

### Native transport symbol (.19)

The custom modern train symbol is superseded by the client-owned neutral purple
portal atlas (PortalPurple on Era, portalpurple on Forever). No custom graphic
is required at runtime. Multi-level entrance placement remains unchanged.
A tram timetable is not implemented: coordinate sampling during real rides can
provide direction and station arrival/departure observations for a future local
calibration. Unobserved/server-reset schedules must not be presented as synced.

### Tram recording test (.20)

/ptmaps tram start begins explicit local recording inside world 369 with valid
coordinates. /ptmaps tram stop finishes; /ptmaps tram status reports the latest
run. Samples are taken at most four times per second with actual monotonic times,
raw north/west/Z, world and optional reported movement speed. Missing positions
are marked; stalls never create catch-up samples. Exit from world 369 stops it.
It runs with the map closed and never writes native map state. No timer/arrival
inference is performed yet. Record a stationary wait, ride, stop, and return ride;
avoid walking in the car for this baseline. Runs live in
PatchToolsMapsDB.tramRecordings and persist to disk on reload/logout. Reload
marks an unfinished run interrupted and does not resume recording. Up to five
runs, 7200 samples / 30 minutes per run; full storage refuses additional recordings
without overwriting previous data. No character names or chat are collected.
The tram marker now uses a desaturated client portal atlas, 32 local / 22 overview
units. It is a native grayscale portal, not a copy of the wiki image.

### Local tram timer prototype (.21)

The test timer is enabled for this prototype. It only synchronizes after a
stationary endpoint observation (at least one second) followed by three
consistent fast displacement samples away from that station. Getting on halfway
through a ride does not invent a departure. Walking-speed movement does not sync.
A gap over two seconds or a coordinate jump invalidates the observed phase.
The estimated model uses the first real recording: 59 seconds travel + 11 seconds
stop, 140 seconds for the observed car's round trip. It does not claim the second
car shares that phase. Phase expires after five minutes without a new departure;
reload/relog never restore it. No cross-client data or server epoch is assumed.
The tram view shows estimated arrival/departure in its own bottom bar; entrance
and exit tooltips show the observed car's estimated departure at that city.
/ptmaps tram timer prints the current estimate; /ptmaps tram timer off disables;
/ptmaps tram timer on resets and enables observation. Recording commands remain.
Replay of tram-ride-1.json detects both real departures, at t=10.735 and 80.497,
with confirmation about .75 seconds later. Live accuracy still needs testing.

The icon is the original neutral Mine POI from native texture 136441, cell 1
(Forever: 16..32 by 0..16 on a 256x512 sheet; Era: 0..16 by 0..16 on a 128x128 sheet), directly matching the user's classic mine
reference. It replaces the incorrect desaturated generic portal. No custom or
wiki artwork is shipped. Native sheet verified present in both installed clients.

### Adaptive two-car phase (.22)

The user confirmed cars run in opposite phases. Display uses a half-cycle,
independent of station/direction: next train arrival, then train departure.
Unrounded initial timing is 58.85 + 11 s. Each observed endpoint arrival after
an actual ride updates travel duration, and departure after that arrival updates
stop duration. Both are measured in monotonic seconds; rounding is display-only.
Observed arrival corrects the current stop immediately; every departure resets
phase. Acceptance ranges: ride 40..100 s, stop 3..45 s. Unsynced/mid-ride starts,
gaps, and the five-minute expiry retain their previous guards. The phase remains
estimated; standing on a platform provides no transport motion observation.
/ptmaps tram timer also prints learned ride/stop durations and arrival count.
Tests include six arrivals with deliberately different timings and neutral
half-cycle predictions, plus replay of the original real ride. Live multi-round
accuracy and both-car phase still need testing. No measurement data overwritten.

### Independent tram car clocks (.23)

The assumed fixed half-cycle relationship proved inaccurate in live testing.
Removed it entirely. /ptmaps tram car 1 and /ptmaps tram car 2 select independent
observation clocks; the user must select the actual car upon switching. Default
is car 1. No inference from direction, phase or overlapping player coordinates.
Each clock learns outbound/inbound travel, each station stop, and its full cycle
from repeat departures at the same station. Each clock has its own expiry.
Until one full cycle is measured, its explicit estimate uses the sum of observed
legs/stops with prior values for unknown legs. The other car is never invented.
With only one valid clock, the UI explicitly warns that the other may arrive
sooner. With two, next arrival/current departure is chosen for the relevant
station. Labels remain neutral; tooltips use their target station and the tram
view uses the current station or selected ride destination internally.

Calibration: stay aboard car 1 for a complete round trip and the next departure
from the starting station; then select car 2 and repeat. Live multi-car accuracy
is not established by simulated tests. Raw recordings remain unchanged. Compact
arrival/departure diagnostics, including selected car, time and coordinates,
are saved in PatchToolsMapsDB.tramTimerObservations (latest 256 events), flushed
on normal reload/logout. Runtime clocks still never resume after reload.
Tests cover independent clocks, unequal direction/stop times, full-cycle
measurement, earliest arrival selection and rejection of a phantom second car.
