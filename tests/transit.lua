local now,server=100,1700000000
function GetTime() return now end
function GetServerTime() return server+now end
function GetNormalizedRealmName() return "TestRealm" end
local build="123"
function GetBuildInfo() return "test",build end
function GetChannelName() return 7 end
function LeaveChannelByName() end
function IsInGuild() return false end
function IsInGroup() return false end
local active,peers={},{}
function UnitName() return active.name end
function CreateFrame()
    return {SetScript=function(f,key,fn) f[key]=fn end,RegisterEvent=function() end}
end
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end}
function C_ChatInfo.SendAddonMessage(prefix,text,dist,target)
    local sender=active
    for _,other in ipairs(peers) do
        if other~=sender and (dist~="WHISPER" or target==other.name) then
            active=other
            other.Transit:Receive(prefix,text,dist,sender.name)
        end
    end
    active=sender
end
PatchTools={isForever=true}
local function client(name,db)
    local m={name=name,db=db or {}}
    for _,module in ipairs({"TransportCatalog","Transit","TransitMapUtils","TransitComm","EntranceIcons","TransitPins","MapTrace"}) do
        assert(loadfile(MAPS_PATH..module..".lua"))("PatchToolsMaps",m)
    end
    active=m; m:InstallTransit()
    peers[#peers+1]=m
    return m
end
local a=client("TesterA")
build="124"
local b=client("TesterB")
assert(a.Transit.scope=="forever:TestRealm" and a.Transit.scope==b.Transit.scope)
active=a
local t=a.Transit
for id,route in pairs(t.routes) do
    assert(#route.stops>=2 and #route.gates>0)
    local last=-1
    for _,p in ipairs(route.points) do assert(p[1]>=last); last=p[1] end
    assert(math.abs(last-route.period)<.01)
    assert(not t:Phase(id,t:Now()))
end
local function crossing(id)
    local route=t.routes[id]
    for _,g in ipairs(t.gates[route.points[1][2]]) do
        if g.id==id then
            t.prev=nil
            local x=g.x
            if id==2 then x=-45 end
            t:Sample(t:Now()-.5,x-8*g.dx,g.y-8*g.dy,route.points[1][2])
            t:Sample(t:Now(),x+8*g.dx,g.y+8*g.dy,route.points[1][2])
            if t.clocks[id] then return end
        end
    end
    error("unrecognized route "..id)
end
for _,id in ipairs({1,2,241,285}) do
    crossing(id)
    assert(b.Transit.clocks[id] and not b.Transit.clocks[id].own)
    local phase=t:Phase(id,t:Now())
    assert(math.abs(phase-b.Transit:Phase(id,t:Now()))<.03)
    assert(t:Position(id,phase))
end
local stop=t.routes[241].stops[1]
assert(t:Wait(241,stop,t:Now())>=0)
-- A fresh observer catches up without riding. Disabled sync ignores packets.
local c=client("TesterC"); active=c
c.Transit:Broadcast("Q")
now=now+6;active=a
for _=1,10 do t:NetworkTick() end
assert(c.Transit.clocks[1])
c:SetTransportSync(false)
local prev=c.Transit.clocks[1].t
c.Transit:Receive("PTMTransit1",t.scope.."|D|1|"..(prev+3).."|10|143.333|4","GUILD","TesterA")
assert(c.Transit.clocks[1].t==prev)
assert(not t:Accept(888,t:Now(),0,1,0,t:Now(),false))
assert(not t:Accept(1,t:Now(),0,0/0,0,t:Now(),false))
now=now+1802; assert(not t:Phase(1,t:Now()))
-- A skipped world/teleport alone never calibrates a ride.
a.Transit.prev=nil
local old=t.clocks[241].t
t:Sample(t:Now(),120,300,0); t:Sample(t:Now()+.5,-1000,-3800,1)
assert(t.clocks[241].t==old)
print("PASS transport geometry, two rail clocks, ship/zeppelin crossings, peer broadcast, late join, opt-out and expiry")

local clock={t=server+now,phase=10,period=143.333,lane=4,own=true}
local saved={["forever:123:TestRealm"]={[1]=clock},["era:123:TestRealm"]={[2]=clock},
    ["forever:123:OtherRealm"]={[2]=clock}}
local upgraded=client("Upgrade",{transportClocks=saved}).Transit
assert(upgraded.clocks[1] and not upgraded.clocks[2])
assert(not saved["forever:123:TestRealm"] and saved["era:123:TestRealm"] and saved["forever:123:OtherRealm"])
local packet="|D|2|"..clock.t.."|20|143.333|-45"
for _,scope in ipairs({"era:123:TestRealm","forever:OtherRealm"}) do
    upgraded:Receive("PTMTransit1",scope..packet,"GUILD","Legacy")
    assert(not upgraded.clocks[2])
end
upgraded:Receive("PTMTransit1","forever:123:TestRealm"..packet,"GUILD","Legacy")
assert(upgraded.clocks[2])
print("PASS cross-build sync and migration, isolated by flavor and realm")

-- Native world projection for stops/moving pins, followed by the tram interior.
local canvas={GetFrameLevel=function() return 20 end,GetScale=function() return 1 end}
a.map={IsShown=function() return true end, GetMapID=function() return 1415 end,
    GetCanvas=function() return canvas end,ScrollContainer={GetCanvasScale=function() return 1 end}}
function a:UseCustomFrame() return true end
function a:GetReadyLayerIndex() return 1 end
function a:ApplyEntranceIcon(pin,kind) pin.kind=kind end
function a:T(k,...) return k end
CreateVector2D=function(x,y) return {GetXY=function() return x,y end} end
C_Map={GetMapArtLayers=function() return {{layerWidth=1000,layerHeight=660}} end,
    GetMapPosFromWorldPos=function(world,vec,id)
        if world==0 and id==1415 then return id,CreateVector2D(.5,.4) end
    end,GetMapInfo=function() return {name="Test stop"} end}
local noop=function() end
GameTooltip={IsOwned=function() return false end,SetOwner=noop,SetText=noop,AddLine=noop,Show=noop}
CreateFrame=function(_,_,parent)
    return {parent=parent,RegisterForClicks=noop,RegisterEvent=noop,SetScript=function(f,k,v) f[k]=v end,
        GetParent=function(f) return f.parent end,SetParent=function(f,v) f.parent=v end,
        CreateTexture=function() return {SetAllPoints=noop,SetTexture=noop,SetTexCoord=noop} end,
        GetFrameLevel=function(f) return f.level end,SetFrameLevel=function(f,v) f.level=v end,
        IsShown=function(f) return f.shown end,SetSize=function(f,w) f.width=w end,ClearAllPoints=noop,SetPoint=function(f,_,_,_,x,y) f.x,f.y=x,y end,
        Show=function(f) f.shown=true end,Hide=function(f) f.shown=false end}
end
now=now-1802
a.db.tramTimerTest=true
t:Draw()
assert(t.pins["1/0"].shown and t.pins["241/2"].shown)
t.pins["241/2"]:OnEnter()
a.placeView={IsShown=function() return true end,placeID="tram",canvas=canvas,
    data={bounds={west=100,east=-100,south=-3000,north=100}}}
t:Draw();assert(t.pins["1/0"].shown and not t.pins["241/2"].shown)
a.db.transportPins=false;t:Draw();assert(not t.pins["1/0"].shown)
print("PASS transport world pins, dock tooltip, interior tram pins and map setting")

-- A fresh install must show both Auberdine docks in the native map frame,
-- even when the map API has no projection for those world coordinates.
a.db.transportPins=true
a.placeView=nil
function a:UseCustomFrame() return false end
function a.map:GetMapID() return 1439 end
assert(loadfile(MAPS_PATH.."TerrainCatalog.lua"))("PatchToolsMaps",a)
t.clocks={}
t:Draw()
for _,key in ipairs({"293/2","11167/3"}) do
    local pin=assert(t.pins[key],key)
    assert(pin.shown and pin.x>0 and pin.x<1000 and pin.y<0 and pin.y>-660,key)
end
assert(not t.pins["293/0"] or not t.pins["293/0"].shown)
-- Menethil -> Southshore without native projection. After disembarking
-- the marker must follow the clock, then leave Hillsbrad with the ship.
do
    local start, oldMap = now, a.map.GetMapID
    local id = 11167
    local r = t.routes[id]
    function a.map:GetMapID() return 1424 end
    for step=120,402 do
        now=start+step/2
        local world,n,w=t:Position(id,step/2)
        t:Sample(t:Now(),n,w,world)
    end
    assert(t.clocks[id] and t.clocks[id].own)
    t.prev,t.ride=nil,nil
    now=start+r.stops[2][1]+30
    t:Draw()
    local dock,ship=t.pins["11167/2"],t.pins["11167/0"]
    assert(dock.shown and ship and ship.shown,"missing docked ship at Southshore")
    assert(math.abs(ship.x-dock.x)<.01 and math.abs(ship.y-dock.y)<.01)
    assert(math.abs(ship.x-506.69)<.1 and math.abs(ship.y+464.87)<.1)
    now=now+45
    t:Draw()
    assert(ship.shown and ship.x<dock.x,"ship should sail west without further samples")
    now=start+315
    t:Draw()
    assert(not ship.shown and dock.shown,"Kalimdor ship on Eastern Kingdoms map")
    now,a.map.GetMapID=start,oldMap
    t.clocks={}
    t:Draw()
end
local route=t.routes[293]
local stop=route.stops[2]
assert(t:Accept(293,t:Now(),stop[1],route.period,0,t:Now(),true))
C_Map.GetMapPosFromWorldPos=function(world,vec,id)
    if world==1 and id==1439 then return id,CreateVector2D(.33,.4) end
end
t:Draw()
local boat=t.pins["293/0"]
assert(boat.kind=="ship" and t.pins["293/2"].kind=="shipStop")
assert(boat.shown and boat.x==330 and boat.y==-264)
print("PASS visible Auberdine docks before calibration and vehicle within native map bounds")

local dock=t.pins["293/2"]
do
    local oldTom,oldControl=TomTom,IsControlKeyDown
    local target
    TomTom={AddWaypoint=function(_,zone,x,y) return {zone,x,y} end,
        SetCrazyArrow=function(_,uid) target=uid end}
    IsControlKeyDown=function() return false end
    dock:OnClick("RightButton")
    assert(not target and not boat.OnClick)
    IsControlKeyDown=function() return true end
    dock:OnClick("RightButton")
    assert(target[1]==1439 and target[2]==.33 and target[3]==.4)
    for _,pin in pairs(t.pins) do
        assert((pin.OnClick~=nil)==(pin.kind:sub(-4)=="Stop"))
    end
    TomTom,IsControlKeyDown=oldTom,oldControl
end
a:SyncMarkerScale(canvas,3)
assert(dock.width==7 and boat.width==9)
a:SyncMarkerScale(canvas,1)
assert(dock.width==21 and boat.width==27)
local terrainLevel=420
a.terrainFrame={IsShown=function() return true end,GetFrameLevel=function() return terrainLevel end}
for _,level in ipairs({420,720}) do
    terrainLevel=level
    t:Draw()
    assert(dock.shown and dock.level>level and boat.level>dock.level)
end
a.terrainFrame.IsShown=function() return false end
t:Draw()
assert(dock.level==canvas:GetFrameLevel()+3 and boat.level>dock.level)
print("PASS transport pins above terrain across detail zoom transitions")

for _,flavor in ipairs({"f","e"}) do
    PatchTools.isForever=flavor=="f"
    local m=client("Listener",{mapTrace=true})
    m.version="synthetic"
    local tr=m.Transit
    local stamp=math.floor(tr:Now())
    local function receive(key,offset,time,sender)
        tr:Receive("MapUtils","T!"..flavor..key..","..offset..","..(time or stamp),"CHANNEL",sender or "Peer-TestRealm")
    end
    receive(4,0,stamp-1801); receive(4,0,stamp+4); receive(4,360000)
    receive(4,0,stamp,"Peer-OtherRealm")
    tr:Receive("MapUtils","T!"..(flavor=="f" and "e" or "f").."4,0,"..stamp,"GUILD","Peer")
    tr:Receive("MapUtils","T!"..flavor.."invalid;999,0,0","GUILD","Peer")
    assert(not tr.imported)
    local p=math.floor((stamp-176.808)%350.8233331*1000)
    receive(4,p)
    local wait,at=tr:Wait(241,tr.routes[241].stops[2],stamp)
    assert(at and math.abs(wait-50)<.002)
    assert(math.abs(tr:Phase(241,stamp)-192.9)<.002)
    receive(4,p)
    tr:Wait(241,tr.routes[241].stops[2],stamp)
    function m:T(k) return k end
    assert(not m:MapReport():find("MUCountdown",1,true))
    tr:StopText(241,2,stamp)
    tr:StopText(241,2,stamp)
    local report=m:MapReport()
    for _,key in ipairs({"MUAccepted","MUCountdown","MUOld","MUMalformed","MURoute","MURealm","MUFlavor","MUExpired","MUFuture","MUOffset"}) do
        assert(report:find("Check "..key.." n=1 ",1,true),key)
    end
    assert(report:find("Clock 241 source=MapUtils age=0s",1,true))
    assert(not report:find("Peer") and not report:find("TestRealm"))
    assert(not tr:Phase(241,stamp+1801))
    tr:Receive("PTMTransit1",tr.scope.."|Q","GUILD","Peer")
    assert(not tr.pending[241] and not tr.clocks[241])
    receive(2,math.floor((stamp-10)%303.4671354*1000))
    assert(math.abs(tr:Phase(285,stamp)-180.858)<.002)
    receive(5,0); assert(tr:Phase(PatchTools.isForever and 11167 or 295,stamp))
    receive(8,0); assert(not tr:Phase(303,stamp))
    if PatchTools.isForever then
        local p3=math.floor((stamp-355.796)%486.226*1000)
        receive(5,p3,stamp+1)
        local wait3,at3=tr:Wait(11167,tr.routes[11167].stops[3],stamp)
        assert(at3 and math.abs(wait3-49.201)<.002)
    end
    receive(9,0); receive(10,0)
    assert(select(3,tr:Phase(1,stamp))==4.5 and select(3,tr:Phase(2,stamp))==-45.4)
    assert(tr:Accept(241,stamp,9,374.394,0,stamp,true))
    assert(math.abs(tr:Phase(241,stamp)-192.9)<.002 and tr:LocalPhase(241,stamp)==9)
    tr:ShareArrival(241,2,stamp)
    local details=m:MapReport(false,true)
    assert(details:find("Transit 241 MapUtils CHANNEL n=1 age=0 shifts=0 deltaDs=100 crossDs=- countdown=1",1,true))
    m:SetTransportSync(false); receive(4,p)
    assert(not tr.imported and not tr:Phase(285,stamp))
end
print("PASS passive MapUtils import, dock order, tram lanes, isolation, freshness, local priority and opt-out")

do
    local packets={}
    C_ChatInfo.SendAddonMessage=function(prefix,msg,dist,target)
        if prefix=="MapUtils" then
            assert(target=="7" and dist=="CHANNEL")
            packets[#packets+1]=msg
        end
    end
    for _,forever in ipairs({true,false}) do
        PatchTools.isForever=forever
        local m=client("Rider")
        local tr=m.Transit
        local pt=tr.routes[241].points[1]
        local function arrive(t)
            tr.ride={id=241,world=1,t=t-8,moving=t-.5}
            for i=0,4 do tr:ObserveArrival(t+i*.5,pt[3],pt[4],1,.5,0) end
        end
        local start=#packets
        arrive(1700000000); assert(#packets==start)
        m.db.shareArrivals=true
        arrive(1700000000); arrive(1700000040)
        assert(#packets==start+1)
        local phase,stamp=packets[#packets]:match("^T!"..(forever and "f" or "e").."4,(%d+),(%d+)$")
        assert(tonumber(stamp)==1699999999 and (1699999999.75-phase/1000)%350.8233331<.002)
        m:SetTransportSync(false)
        m.db.mapTrace=true
        local count=0
        function m:RecordArrival(id,i) assert(id==241 and i==1); count=count+1 end
        arrive(1700001000)
        assert(#packets==start+1 and count==1)
    end
    print("PASS opt-in MapUtils announcements, rate limit and offline trace")
end

do
    local m=client("History",{mapTrace=true})
    local tr=m.Transit
    local start=tr:Now()
    local p=tr.routes[241].period
    assert(tr:Accept(241,start,p-2,p,0,start,false,"PARTY"))
    m:CheckClock(241,tr.clocks[241],"Position")
    assert(tr:Accept(241,start+1,3,p,0,start+1,true))
    m:RecordTransportTransfer()
    assert(tr:Accept(241,start+2,4,p,0,start+2,true))
    now=now+1900
    local report=m:MapReport()
    assert(not tr:LocalPhase(241,tr:Now()))
    assert(report:find("Clock 241 source=Own age=1898s",1,true))
    assert(not report:find("Transit 241",1,true))
    local details=m:MapReport(false,true)
    assert(details:find("Transit 241 PTM PARTY",1,true))
    assert(details:find("shifts=1 deltaDs=-40 crossDs=-40 countdown=0 position=1",1,true))
    assert(not details:find("TestRealm",1,true))
    m:ClearMapTrace()
    assert(not m:MapReport(false,true):find("Transit 241",1,true))
    print("PASS transport history after expiry, wraparound, transfer and reset")
end

do
    for _,forever in ipairs({true,false}) do
        PatchTools.isForever=forever
        local m=client("SyntheticTram",{mapTrace=true})
        local tr=m.Transit
        tr.Announce=function() end
        local start=tr:Now()
        local function ride(id,departure,reverse,gap)
            local lane=id==1 and 4.5 or -45.4
            for i=-6,122 do
                local step=math.max(0,math.min(118,i))
                if not gap or i<35 or i>43 then
                    tr:Sample(departure+i*.5,lane,-11.4+2482.28*(reverse and 118-step or step)/118,369)
                end
            end
        end
        assert(tr:Accept(1,start,0,143.333,4.5,start,false,"PARTY"))
        assert(tr:Accept(2,start,71,143.333,-45.4,start,false,"GUILD"))
        ride(1,start,false)
        local r=m.db.mapStats.transport.rides
        assert(#r==1 and r[1].error==4 and r[1].source=="PTM" and r[1].peer=="PTM" and r[1].offset==714)
        for i=5,26 do tr:Sample(start+59+i*.5,4.5,2470.88,369) end
        tr:Sample(start+72.5,4.5,2450,369)
        assert(r[1].dwell==130)
        m:RecordTransportTransfer()
        ride(1,start+144,false)
        assert(r[2].drift==7 and r[2].peerShift==1)
        ride(2,start+216,true)
        assert(r[3].id==2 and r[3].stop==2 and r[3].ride==590)
        ride(2,start+300,true,true)
        assert(#r==3)
        assert(m:MapReport():find("Tram 1 1 590 130 PTM 4 PTM 714 59 0 0 -",1,true))
        for i=1,10 do ride(1,start+500+i*145,false) end
        assert(#r==8 and not r[8].peer)
        m:ClearMapTrace()
        assert(not m.tramSample and not m.tramReference and not m:MapReport():find("Tram ",1,true))
    end
    print("PASS both trains, both clients, measured dwell, forecast error, transfers, gaps and expiry")
end

do
    PatchTools.isForever=true
    local m=client("Shift",{mapTrace=true})
    local tr=m.Transit
    local period=tr.routes[241].period
    m:CheckTransferGate(241,100,period-2,0)
    tr.driver.OnEvent(nil,"SHARD_TRANSFER")
    m:CheckTransferGate(241,105,3.2,0)
    assert(m:MapReport():find("Transfer 241 50 -2 0",1,true))
    m:CheckTransferGate(285,110,40,0)
    tr.driver.OnEvent(nil,"SHARD_TRANSFER")
    m:CheckTransferGate(285,120,49,1)
    assert(m:MapReport():find("Transfer 285 100 10 1",1,true))
    tr.driver.OnEvent(nil,"SHARD_TRANSFER")
    m:CheckTransferGate(285,250,51,1)
    assert(#m.db.mapStats.transport.changes==2)
    print("PASS ship and zeppelin transfer drift, world transition and stale samples")
end
