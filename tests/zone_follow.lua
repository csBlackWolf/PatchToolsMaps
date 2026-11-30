local Maps={db={followPlayerZone=true}}
assert(loadfile(MODULE_PATH))("PatchToolsMaps",Maps)
local best,combat,displayed,shown=1429,false,1429,true
local changes=0
C_Map={GetBestMapForUnit=function(unit) assert(unit=="player"); return best end}
function InCombatLockdown() return combat end
local scripts={}
Maps.map={GetMapID=function() return displayed end,IsShown=function() return shown end,
    SetMapID=function(_,id) assert(not combat); changes=changes+1; displayed=id end,
    HookScript=function(_,event,fn) scripts[event]=fn end}
Maps:InstallZoneFollow()
Maps:PlayerZoneChanged(); assert(changes==0)
best=1431; Maps:PlayerZoneChanged(); assert(displayed==1431 and changes==1)
-- Looking at a different map must not be interrupted.
displayed=1453; best=1433; Maps:PlayerZoneChanged(); assert(displayed==1453 and changes==1)
displayed=1433; best=nil; Maps:PlayerZoneChanged(); assert(Maps.playerMapID==1433)
best=1436; Maps:PlayerZoneChanged(); assert(displayed==1436 and changes==2)
Maps.db.followPlayerZone=false; best=1429; Maps:PlayerZoneChanged(); assert(changes==2)
Maps.db.followPlayerZone=true; shown=false; best=1431; Maps:PlayerZoneChanged(); assert(changes==2)
shown=true; displayed=1431; scripts.OnShow()
combat=true; best=1433; Maps:PlayerZoneChanged(); assert(changes==2 and Maps.zoneFollowPending)
best=1436; Maps:PlayerZoneChanged(); assert(changes==2)
combat=false; Maps:FlushZoneFollow(); assert(displayed==1436 and changes==3)
combat=true; best=1429; Maps:PlayerZoneChanged(); displayed=1453
combat=false; Maps:FlushZoneFollow(); assert(displayed==1453 and changes==3 and not Maps.zoneFollowPending)
displayed=1429; scripts.OnShow(); combat=true; best=1431; Maps:PlayerZoneChanged()
scripts.OnHide(); combat=false; Maps:FlushZoneFollow(); assert(changes==3)
displayed=1431; scripts.OnShow(); combat=true; best=1433; Maps:PlayerZoneChanged()
Maps.db.followPlayerZone=false; combat=false; Maps:FlushZoneFollow(); assert(changes==3)
-- No location yet after a loading screen: do not navigate to a stale target.
Maps.db.followPlayerZone=true; displayed=1433; scripts.OnShow()
combat=true; best=1436; Maps:PlayerZoneChanged(); best=nil
combat=false; Maps:FlushZoneFollow(); assert(changes==3)
C_Map={}; assert(Maps:GetPlayerMapID()==nil)
print("PASS: optional zone following, deliberate browsing, closed windows, loading screens and combat deferral")
