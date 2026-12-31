local _,Maps=...
-- Fixed counters only. Never include event payloads or the general debug log.
local function Stats(self)
    local stats=self.db.mapStats
    if not stats or stats.version~=self.version then
        stats={version=self.version}
        self.db.mapStats=stats
    end
    return stats
end
-- Only fixed check names and aggregate outcomes are exported. No packet,
-- sender, player location, waypoint label or arbitrary SavedVariables fields.
local checks={"Zoom","ZoomRestore","ParentFit","ZoneFollow","PlayerFollow","RevealTiles",
    "TerrainTiles","PortalPosition","MarkerSize","Atlas","AtlasLoot","TramView",
    "TomTom","BlizzardPin","WaypointUnavailable","PTMClock","OwnClock",
    "MUReceived","MUAccepted","MUMalformed","MURealm","MUFlavor","MURoute",
    "MUExpired","MUFuture","MUOffset","MUOld","MUCountdown","MUPosition",
    "OwnCountdown","PTMCountdown","OwnPosition","PTMPosition"}
local allowedCheck={}
for _,key in ipairs(checks) do allowedCheck[key]=true end
function Maps:CheckMap(key,passed)
    if not self.db or not self.db.mapTrace or not allowedCheck[key] then return end
    local stats=Stats(self)
    stats.checks=stats.checks or {}
    local row=stats.checks[key] or {n=0,failed=0}
    stats.checks[key]=row
    row.n=row.n+1
    if passed==false then row.failed=row.failed+1 end
    stats.checkCount=(stats.checkCount or 0)+1
end

-- Only fixed route IDs and distributions survive the session. No sender or packets.
local paths={CHANNEL=true,GUILD=true,PARTY=true,RAID=true,INSTANCE_CHAT=true,WHISPER=true,Local=true}
local function ledger(self)
    local stats=Stats(self)
    stats.transport=stats.transport or {transfers=0,rows={}}
    return stats.transport
end
function Maps:RecordTransportTransfer()
    if not self.db.mapTrace then return end
    local log=ledger(self)
    self.tramSample=nil
    log.transfers=math.min(999999,log.transfers+1)
end
function Maps:RecordTransport(id,c,channel,now)
    if not self.db.mapTrace or not self.Transit.routes[id] then return end
    local source=c.own and "Own" or c.spec and "MapUtils" or "PTM"
    if c.own then channel="Local" end
    if not paths[channel] then return end
    local log=ledger(self)
    local rows=log.rows[id] or {}
    log.rows[id]=rows
    local key=source.."/"..channel
    local r=rows[key] or {source=source,path=channel,n=0}
    rows[key]=r
    r.n,r.t,r.layer=math.min(999999,r.n+1),c.t,log.transfers
    r.position,r.countdown=false,false
    self.transportRefs=self.transportRefs or setmetatable({},{__mode="k"})
    self.transportRefs[c]=r
    self.transportPairs=self.transportPairs or {}
    local pair=self.transportPairs[id] or {}
    self.transportPairs[id]=pair
    pair[source]=c
    local own=pair.Own
    if not own or now-own.t>1800 then return end
    local tr=self.Transit
    local period=tr.routes[id].period
    local function phase(clock)
        if not clock.spec then return (clock.phase+(now-clock.t)*period/clock.period)%period end
        return tr:ImportedPhase(id,now,nil,clock)
    end
    local base=phase(own)
    if not base then return end
    for kind,other in pairs(pair) do
        if kind~="Own" and (c==own or c==other) and now-other.t<=1800 then
            local actual=phase(other)
            local target=self.transportRefs[other]
            if actual and target then
                -- Shortest signed offset in nominal route seconds, including wraparound.
                local delta=math.floor(((actual-base+period/2)%period-period/2)*10+.5)
                if target.layer~=self.transportRefs[own].layer then target.across=delta else target.delta=delta end
            end
        end
    end
end
-- Only complete stationary-to-stationary rides. Keep observations separate from
-- live clocks so a new gate sample cannot revise the departure prediction.
local function ds(seconds)
    return math.floor(seconds*10+.5)
end
local function clockSource(c)
    return c.own and "Own" or c.spec and "MapUtils" or "PTM"
end
local function signed(a,b,p)
    return (a-b+p/2)%p-p/2
end
function Maps:SampleTram(tr,prev,t,x,y,world)
    local s=self.tramSample
    self.tramSample=nil
    if not self.db.mapTrace or world~=369 or not prev or prev.world~=369 then return end
    local dt=t-prev.t
    if dt<=0 or dt>1 or math.abs(x-prev.x)>2 then return end
    local id=math.abs(x-4.5)<20 and 1 or math.abs(x+45.4)<20 and 2
    if not id then return end
    local route=tr.routes[id]
    local log=ledger(self)
    local speed=(y-prev.y)/dt
    local station=math.abs(y+11.4)<60 and 2 or math.abs(y-2470.88)<60 and 1
    if math.abs(speed)>65 then return end
    if math.abs(speed)<.15 then
        if not station then return end
        if s and s.id==id and s.from==station and not s.start then
            self.tramSample=s
            return
        end
        local arrival=prev.t
        local stopped={id=id,from=station,since=arrival}
        self.tramSample=stopped
        if not s or s.id~=id or not s.start or s.from==station then return end
        local duration=arrival-s.start
        if duration<40 or duration>85 then return end
        local row={id=id,stop=station,ride=ds(duration),source=s.source,shift=log.transfers}
        if s.expected then row.error=ds(arrival-s.expected) end
        local other=3-id
        local phase,_,_,clock=tr:Phase(other,arrival)
        if phase and clock and arrival-clock.t<=300 and clock.t<=arrival then
            -- Positive modular phase of train 2 relative to train 1.
            row.offset=ds(((phase-route.stops[station][1])*(id==1 and 1 or -1))%route.period)
            row.peer=clockSource(clock)
            row.peerAge=math.floor(arrival-clock.t)
            local ref=self.transportRefs and self.transportRefs[clock]
            row.peerShift=ref and (ref.layer~=log.transfers and 1 or 0)
        end
        self.tramReference=self.tramReference or {}
        local key=id*10+station
        local last=self.tramReference[key]
        if last and arrival>last.t and arrival-last.t<=1800 and last.shift~=log.transfers then
            row.drift=ds(signed(arrival,last.t,route.period))
        end
        self.tramReference[key]={t=arrival,shift=log.transfers}
        log.rides=log.rides or {}
        if #log.rides>=8 then table.remove(log.rides,1) end
        table.insert(log.rides,row)
        stopped.row=row
        return
    end
    if not s or s.id~=id or (s.from==2 and speed<0) or (s.from==1 and speed>0) then return end
    if not s.start then
        if prev.t-s.since<1 then return end
        s.start=prev.t
        if s.row and s.start-s.since<=40 then s.row.dwell=ds(s.start-s.since) end
        local wait,at,c=tr:Wait(id,route.stops[3-s.from],s.start)
        if wait and not at and wait<90 then
            s.expected=s.start+wait
            s.source=clockSource(c)
        end
    end
    if t-s.start<=85 then self.tramSample=s end
end
-- Compare consecutive personal route crossings only. A change of world
-- coordinates flags crossings that may also include a loading screen.
function Maps:CheckTransferGate(id,t,phase,world)
    local log=ledger(self)
    local last=self.transferGate
    self.transferGate={id=id,t=t,phase=phase,world=world,shift=log.transfers}
    if not last or last.id~=id or last.shift+1~=log.transfers then return end
    local gap=t-last.t
    if gap<=0 or gap>120 then return end
    local delta=signed(last.phase+gap,phase,self.Transit.routes[id].period)
    log.changes=log.changes or {}
    if #log.changes>=8 then table.remove(log.changes,1) end
    table.insert(log.changes,{id=id,gap=ds(gap),drift=ds(delta),changed=world~=last.world and 1 or 0})
end
local function tramReport(stats,lines)
    local log=stats.transport
    for _,r in ipairs(log and log.changes or {}) do
        lines[#lines+1]=table.concat({"Transfer",r.id,r.gap,r.drift,r.changed}," ")
    end
    if not log or not log.rides then return end
    for _,r in ipairs(log.rides) do
        lines[#lines+1]=table.concat({"Tram",r.id,r.stop,r.ride,r.dwell or "-",r.source or "-",r.error or "-",
            r.peer or "-",r.offset or "-",r.peerAge or "-",r.peerShift or "-",r.shift,r.drift or "-"}," ")
    end
end
local function historical(self,id,now,lines)
    local log=Stats(self).transport
    local rows=log and log.rows[id]
    if not rows then return end
    local newest
    local keys={}
    for key in pairs(rows) do keys[#keys+1]=key end
    table.sort(keys)
    for _,key in ipairs(keys) do
        local r=rows[key]
        if paths[r.path] and (r.source=="Own" or r.source=="PTM" or r.source=="MapUtils") then
            if not newest or newest.t<r.t then newest=r end
            if lines then
                lines[#lines+1]=("Transit %d %s %s n=%d age=%d shifts=%d deltaDs=%s crossDs=%s countdown=%d position=%d"):format(
                    id,r.source,r.path,r.n,math.max(0,math.floor(now-r.t)),log.transfers-r.layer,
                    r.delta and ("%d"):format(r.delta) or "-",r.across and ("%d"):format(r.across) or "-",r.countdown and 1 or 0,r.position and 1 or 0)
            end
        end
    end
    return newest
end

-- Count each clock once per use, never every animation frame. Keep these
-- references in memory only. An imported-format local arrival is still ours.
function Maps:CheckClock(id,clock,kind)
    if not self.db.mapTrace or not clock then return end
    self.checkedClocks=self.checkedClocks or {}
    local seen=self.checkedClocks[id] or {}
    self.checkedClocks[id]=seen
    if seen[kind]==clock then return end
    seen[kind]=clock
    local r=self.transportRefs and self.transportRefs[clock]
    if r and r.t==clock.t then r[kind:lower()]=true end
    local source=clock.own and "Own" or clock.spec and "MU" or "PTM"
    self:CheckMap(source..kind)
end

local function CheckReport(self,stats,lines,history)
    for _,key in ipairs(checks) do
        local row=stats.checks and stats.checks[key]
        if row then
            lines[#lines+1]=("Check %s n=%d failed=%d"):format(key,row.n,row.failed)
        end
    end
    local transit=self.Transit
    if not (transit and transit.routes and transit.epoch) then return end
    local now=transit:Now()
    local ids={}
    for id in pairs(transit.routes) do ids[#ids+1]=id end
    table.sort(ids)
    lines[#lines+1]="Transport sync="..tostring(self.db.transportSync~=false)
    for _,id in ipairs(ids) do
        local clock,source
        if transit:ImportedPhase(id,now) then
            clock=transit.imported[id]
            source=clock.own and "Own" or "MapUtils"
        elseif transit:LocalPhase(id,now) then
            clock=transit.clocks[id]
            source=clock.own and "Own" or "PTM"
        end
        local last=historical(self,id,now,history and lines)
        if not clock and last then
            lines[#lines+1]=("Clock %d source=%s age=%ds countdown=%s position=%s"):format(
                id,last.source,math.max(0,math.floor(now-last.t)),tostring(last.countdown),tostring(last.position))
        elseif clock then
            local seen=self.checkedClocks and self.checkedClocks[id]
            lines[#lines+1]=("Clock %d source=%s age=%ds countdown=%s position=%s"):format(
                id,source,math.max(0,math.floor(now-clock.t)),tostring(seen~=nil and seen.Countdown==clock),
                tostring(seen~=nil and seen.Position==clock))
        end
    end
end

function Maps:RecordMapMetric(key,start,context)
    if not self.db or not self.db.mapTrace then return end
    local stats=Stats(self)
    local row=stats[key] or {n=0,total=0,max=0}
    stats[key]=row
    row.n=row.n+1
    if context then return end
    stats.samples=(stats.samples or 0)+1
    if not start then stats.faults=(stats.faults or 0)+1 end
    if start then
        local ms=math.max(0,debugprofilestop()-start)
        row.total=row.total+ms
        row.max=math.max(row.max,ms)
    end
end
-- One reference platform per line prevents overlapping round trips from
-- counting several times. Raw timestamps are session-only.
function Maps:RecordArrival(id,index,stamp,period)
    if not self.db.mapTrace then return end
    self.tripStarts=self.tripStarts or {}
    local prev=self.tripStarts[id]
    if not prev or stamp-prev.t>period*1.25 then
        self.tripStarts[id]={index=index,t=stamp}
        return
    end
    if index~=prev.index or stamp-prev.t<period*.75 then return end
    local seconds=stamp-prev.t
    prev.t=stamp
    local stats=Stats(self)
    stats.trips=stats.trips or {}
    local function add(rows)
        local row=rows[id] or {n=0,sum=0,min=seconds,max=seconds}
        rows[id]=row
        row.n,row.sum=row.n+1,row.sum+seconds
        row.min,row.max=math.min(row.min,seconds),math.max(row.max,seconds)
    end
    add(stats.trips)
    local f=self.traceWindow
    if f and f:IsShown() then add(f.newTrips) end
    stats.rounds=(stats.rounds or 0)+1
end

local function Plain(value)
    if (issecretvalue and issecretvalue(value)) or type(value)~="string" then return "" end
    return value
end

-- Some Blizzard-only stacks identify the addon exclusively in the message.
local function AuraFault(entry)
    local msg=Plain(entry.message)
    if not msg:find("GetAuraDataByIndex",1,true) or not msg:find("secret",1,true)
        or not msg:find("tainted by 'PatchToolsMaps'",1,true) then return end
    local stack=Plain(entry.stack)
    if stack:find("InvokeOnAnyEditModeSystemAnchorChanged",1,true) then return "AuraEditMode" end
    if stack:find("ShouldShowMawBuffs",1,true) then return "AuraMawBuffs" end
    return "AuraSecret"
end

local allowed={}
for name in ("Actions AtlasPanel CombatPins Core DeferredPinInput EntranceIcons Forever Frame Locales MapTrace Nova Opacity Options OverlayData Places Reveal Terrain TerrainGeometry TramRecorder TramTimer Transit TransitComm TransitMapUtils TransitPins Window ZoneFollow Zoom"):gmatch("%S+") do
    allowed[name]=true
end
local function Location(entry)
    local function source(text)
        if (issecretvalue and issecretvalue(text)) or type(text)~="string" then return end
        local file,line=text:match("PatchToolsMaps[/\\](%w+)%.lua:%s*(%d+)")
        if allowed[file] and #line<=6 then return file,tonumber(line) end
    end
    local file,line=source(entry.message)
    if not file then file,line=source(entry.stack) end
    return file,line
end

local function Ownership(object,key)
    if not object or type(issecurevariable)~="function" then return end
    local ok,secure,owner=pcall(issecurevariable,object,key)
    if not ok or (issecretvalue and issecretvalue(secure)) then return end
    return secure and "secure" or Plain(owner)=="PatchToolsMaps" and "PatchToolsMaps" or "other"
end
local function Security(lines,object,label,key)
    local state=Ownership(object,key)
    if state then lines[#lines+1]=label.."."..key.."="..state end
end

-- Volatile history, oldest first on export. No stack text, unit data or absolute times.
local codes={secure="S",PatchToolsMaps="M",other="O"}
local function State(object,key)
    return codes[Ownership(object,key)] or "U"
end
local function Age(now,thenTime)
    return thenTime and math.min(999999,math.max(0,math.floor((now-thenTime)*10))) or "-"
end
function Maps:TraceMapStep(step,freeze)
    if not self.db or not self.db.mapTrace then return end
    local now=GetTime()
    local shown=self.map and self.map:IsShown()
    if step=="Hide" then self.traceHiddenAt=now elseif shown then self.traceHiddenAt=nil end
    local scroll=self.map and self.map.ScrollContainer
    local states=State(EditModeManagerFrame,"editModeSystemAnchorDirty")
        ..State(ObjectiveTrackerFrame,"Update")..State(_G,"ShouldShowMawBuffs")
        ..State(scroll,"currentScale")..State(scroll,"currentScrollX")..State(scroll,"currentScrollY")
    local history=self.traceHistory or {head=0}
    self.traceHistory=history
    history.head=history.head%20+1
    history[history.head]={time=now,step=step,states=states,combat=InCombatLockdown() and 1 or 0,shown=shown and 1 or 0}
    if not freeze then return end
    local rows={"HiddenDs "..Age(now,self.traceHiddenAt)}
    for offset=1,20 do
        local row=history[(history.head+offset-1)%20+1]
        if row then
            rows[#rows+1]=("Step %s %d %d %d %s"):format(row.step,Age(now,row.time),row.combat,row.shown,row.states)
        end
    end
    self.traceSnapshot=rows
end

local function Snapshot(lines)
    Security(lines,EditModeManagerFrame,"EditMode","editModeSystemAnchorDirty")
    Security(lines,ObjectiveTrackerFrame,"Tracker","Update")
    Security(lines,_G,"Blizzard","ShouldShowMawBuffs")
    local bg=BugGrabber
    if not (bg and bg.GetDB and bg.GetSessionId) then return end
    local ok,db=pcall(bg.GetDB,bg)
    local valid,session=pcall(bg.GetSessionId,bg)
    if not ok or type(db)~="table" or not valid or type(session)~="number" or session<0 then return end
    local seen,count,newest={},0,nil
    for i=#db,math.max(1,#db-99),-1 do
        local entry=db[i]
        if type(entry)=="table" and not entry.source and entry.session==session then
            local fault=AuraFault(entry)
            if not fault then
                local file,line=Location(entry)
                if file then fault=file..":"..line end
            end
            if fault and not seen[fault] then
                lines[#lines+1]="BugGrabber session: "..fault
                newest=newest or fault
                seen[fault]=true
                count=count+1
                if count==12 then break end
            end
        end
    end
    return newest
end

-- Keep the deployed PTM1/PTM2 parser compatible with the public alpha.
local reportVersion = "0.4.0-terrain.49"
function Maps:MapReport(manual,history)
    if not self.db.mapTrace and not manual then return "" end
    local stats=self.db.mapTrace and Stats(self) or {}
    local lines={"PatchToolsMaps "..reportVersion.." / "..(PatchTools.isForever and "Forever" or "Era")}
    local _,build=GetBuildInfo()
    lines[#lines+1]="Build "..(tonumber(build) or 0).." / BugGrabber "..(BugGrabber and "yes" or "no")
    lines[#lines+1]="Recording="..tostring(self.db.mapTrace==true).." customFrame="..tostring(self.db.customFrame==true)
    if manual then
        local ids=self.sessionFaults or {}
        local recent=Snapshot(lines)
        if #ids>0 or recent then
            local code=table.concat({"PTM1",PatchTools.isForever and "F" or "E",reportVersion,
                tostring(tonumber(build) or 0),ids[#ids] or recent},"|")
            lines[#lines+1]=code
        end
        for _,id in ipairs(ids) do lines[#lines+1]="Detected: "..id end
    end
    if not self.db.mapTrace then return table.concat(lines,"\n") end
    for _,line in ipairs(self.traceSnapshot or {}) do lines[#lines+1]=line end
    for _,key in ipairs({"AuraEditMode","AuraMawBuffs","AuraSecret","AuraCombat","AuraOutsideCombat","AuraMapOpen","AuraMapClosed","Refresh","Terrain","Transport","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","LuaErrors"}) do
        local row=stats[key]
        local line=key.." n="..(row and row.n or 0)
        if row and row.max>0 then line=line..(" avg=%.3f ms max=%.3f ms"):format(row.total/row.n,row.max) end
        lines[#lines+1]=line
    end
    CheckReport(self,stats,lines,history)
    tramReport(stats,lines)
    for _,fault in ipairs(stats.errors or {}) do
        lines[#lines+1]=("Lua %s:%d x%d"):format(fault.file,fault.line,fault.count)
    end
    local ids={}
    for id in pairs(stats.trips or {}) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local r=stats.trips[id]
        lines[#lines+1]=("Route %d (s) n=%d sum=%.2f avg=%.2f min=%.2f max=%.2f"):format(
            id,r.n,r.sum,r.sum/r.n,r.min,r.max)
    end
    return table.concat(lines,"\n")
end


local link="addon:PatchToolsMaps:report"
local url="https://reports.taskwolf.de/"

-- Only bounded, known identifiers live in memory. Never persist notifications.
function Maps:QueueMapFault(id)
    if not self.traceDriver then return end
    local ids=self.sessionFaults or {}
    for _,seen in ipairs(ids) do if seen==id then return end end
    if #ids>=12 then return end
    ids[#ids+1]=id
    self.sessionFaults=ids
    if self.faultPending then return end
    self.faultPending=true
    C_Timer.After(2,function() self:RemindMapTrace() end)
end

function Maps:ClearMapTrace()
    self.sessionFaults,self.faultPending,self.nextFaultNotice=nil,nil,nil
    self.traceSnapshot,self.traceHistory,self.traceHiddenAt=nil,nil,nil
    self.db.mapStats=nil
    self.checkedClocks=nil
    self.transferGate=nil
    self.tramSample,self.tramReference=nil,nil
    self.transportPairs,self.transportRefs=nil,nil
    self.tripStarts=nil
    if self.traceWindow then
        self.traceWindow.sentChanges=nil
        self.traceWindow.sentRides=nil
        self.traceWindow.newTrips=nil
        self.traceWindow:Hide()
        self.traceWindow.report:SetText("")
    end
end

-- Parse only known source files. Never store raw error messages, stacks or locals.
function Maps:TraceLuaError(entry)
    if type(entry)~="table" or entry.source then return end
    local fault=AuraFault(entry)
    if fault then
        self:QueueMapFault(fault)
        if not self.db.mapTrace then return end
        local stack=Plain(entry.stack)
        local path=fault
        if fault=="AuraSecret" then
            if stack:find("Blizzard_ObjectiveTracker",1,true) then path="AuraTracker"
            elseif stack:find("Blizzard_EditMode",1,true) then path="AuraLayout"
            elseif stack:find("Blizzard_MawBuffs",1,true) then path="AuraBuffs" end
        end
        self:TraceMapStep(path,true)
        self:RecordMapMetric(fault)
        self:RecordMapMetric(InCombatLockdown() and "AuraCombat" or "AuraOutsideCombat",nil,true)
        self:RecordMapMetric(self.map and self.map:IsShown() and "AuraMapOpen" or "AuraMapClosed",nil,true)
        return
    end
    local file,line=Location(entry)
    if not file then return end
    self:QueueMapFault(file..":"..line)
    if not self.db.mapTrace then return end
    self:RecordMapMetric("LuaErrors")
    local stats=Stats(self)
    stats.errors=stats.errors or {}
    for _,fault in ipairs(stats.errors) do
        if fault.file==file and fault.line==line then fault.count=fault.count+1; return end
    end
    if #stats.errors<10 then table.insert(stats.errors,{file=file,line=line,count=1}) end
end

local function PrintReportNotice(maps,key)
    PatchTools:Print(maps:T(key).." |H"..link.."|h|cff44ff99["..maps:T("TRACE_LINK").."]|r|h")
end

function Maps:RemindMapTrace()
    if not DEFAULT_CHAT_FRAME or InCombatLockdown() then return end
    if not self.faultPending and not self.db.mapTrace then return end
    local now=GetServerTime()
    if self.faultPending then
        if now<(self.nextFaultNotice or 0) then return end
        self.faultPending=nil
        self.nextFaultNotice=now+300
        PrintReportNotice(self,"TRACE_FAULT")
        return
    end
    local stats=Stats(self)
    if now<(self.nextFaultNotice or 0) then return end
    if not IsResting or not IsResting() or (self.traceWindow and self.traceWindow:IsShown()) then return end
    if now<(self.db.nextTraceRequest or 0) then return end
    if (stats.rounds or 0)<=(stats.reportedRounds or 0)
        and (stats.checkCount or 0)<=(stats.reportedChecks or 0)
        and (stats.samples or 0)<=(stats.reportedSamples or 0) then return end
    self.db.nextTraceRequest=now+3600
    PrintReportNotice(self,"TRACE_READY")
end

function Maps:InstallMapTrace()
    if self.traceDriver or not EventRegistry or not EventRegistry.RegisterCallback then return end
    local driver=CreateFrame("Frame")
    self.traceDriver=driver
    driver:RegisterEvent("PLAYER_UPDATE_RESTING")
    driver:SetScript("OnEvent",function() self:RemindMapTrace() end)
    EventRegistry:RegisterCallback("SetItemRef",function(_,target)
        if not (issecretvalue and issecretvalue(target)) and target==link then self:OpenMapTrace() end
    end,driver)
    EventRegistry:RegisterCallback("BugGrabber.BugGrabbed",function(_,id)
        if not BugGrabber or not BugGrabber.GetErrorByID then return end
        local ok,entry=pcall(BugGrabber.GetErrorByID,BugGrabber,id)
        if ok then self:TraceLuaError(entry) end
    end,driver)
    if C_Timer and C_Timer.NewTicker and GetServerTime then
        self.traceTicker=C_Timer.NewTicker(30,function() self:RemindMapTrace() end)
    end
end

Maps.supportsSuiteDialog=true
function Maps:OpenMapTrace(history)
    if InCombatLockdown and InCombatLockdown() then
        if PatchTools.T then PatchTools:Print(PatchTools:T("REPORT_COMBAT")) end
        return
    end
    local f=self.traceWindow
    if not f then
        f=CreateFrame("Frame","PatchToolsMapsTraceWindow",UIParent,"BackdropTemplate")
        self.traceWindow=f
        f:SetSize(610,515); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true); f:SetClampedToScreen(true)
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10})
        f:SetBackdropColor(.045,.04,.035,.99)
        local function label(key,y,font)
            local l=f:CreateFontString(nil,"OVERLAY",font)
            l:SetPoint("TOP",0,y); l:SetWidth(560); l:SetText(self:T(key)); return l
        end
        label("TRACE_WINDOW",-16,"GameFontNormalLarge")
        f.privacy=label("TRACE_PRIVACY",-43,"GameFontHighlightSmall")
        f.help=label("TRACE_PRIVATE",-102,"GameFontHighlightSmall")
        local function field(y,h,multi)
            local edit=CreateFrame("EditBox",nil,f,"BackdropTemplate")
            edit:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"})
            edit:SetBackdropColor(0,0,0,.8)
            edit:SetSize(570,h); edit:SetPoint("TOP",0,y)
            edit:SetMultiLine(multi); edit:SetAutoFocus(false); edit:SetFontObject("ChatFontNormal")
            edit:SetTextInsets(8,8,5,5)
            edit:SetScript("OnMouseUp",function(box) box:SetFocus(); box:HighlightText() end)
            edit:SetScript("OnEscapePressed",function() f:Hide() end)
            return edit
        end
        f.url=field(-155,30,false)
        f.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        f.scroll:SetPoint("TOPLEFT",20,-195); f.scroll:SetSize(542,215)
        f.report=field(0,215,true)
        f.report:ClearAllPoints(); f.report:SetWidth(540)
        f.scroll:SetScrollChild(f.report)
        f.report:SetScript("OnTextChanged",function() f.scroll:UpdateScrollChildRect() end)
        local function button(key,x,fn)
            local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
            b:SetPoint("BOTTOM",x,18); b:SetSize(170,26); b:SetText(self:T(key)); b:SetScript("OnClick",fn)
            return b
        end
        f.disable=button("TRACE_DISABLE",0,function()
            self.db.mapTrace=false
            self:ClearMapTrace()
            self:UpdateOptions()
        end)
        f.disable:ClearAllPoints()
        f.disable:SetPoint("BOTTOM",0,58)
        f.disable:SetSize(360,25)
        f.done=button("TRACE_DONE",-92,function()
            if self.db.mapTrace then
                local stats=Stats(self)
                stats.reportedFaults,stats.reportedSamples=f.faults,f.samples
                stats.reportedRounds=f.rounds
                -- Retire only the samples shown, leaving later measurements intact.
                stats.trips=f.newTrips
                if stats.transport and stats.transport.changes and f.sentChanges then
                    local keep={}
                    for _,row in ipairs(stats.transport.changes) do
                        if not f.sentChanges[row] then keep[#keep+1]=row end
                    end
                    stats.transport.changes=keep
                    f.sentChanges=nil
                end
                if stats.transport and stats.transport.rides and f.sentRides then
                    local keep={}
                    for _,row in ipairs(stats.transport.rides) do
                        if not f.sentRides[row] or f.sentRides[row]~=(row.dwell or -1) then keep[#keep+1]=row end
                    end
                    stats.transport.rides=keep
                    f.sentRides=nil
                end
                stats.reportedChecks=f.checkCount
                self.db.nextTraceRequest=GetServerTime()+3600
            end
            f:Hide()
        end)
        f.close=button("TRACE_CLOSE",92,function() f:Hide() end)
        f:SetScript("OnHide",function() f.report:ClearFocus(); f.url:ClearFocus() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"PatchToolsMapsTraceWindow") end
    end
    local stats=self.db.mapTrace and Stats(self) or {}
    f.disable:SetShown(self.db.mapTrace==true)
    f.privacy:SetText(self:T(self.db.mapTrace and "TRACE_PRIVACY" or "TRACE_PRIVACY_OFF"))
    f.checkCount=stats.checkCount or 0
    f.done:SetShown(self.db.mapTrace==true)
    f.sentChanges={}
    for _,row in ipairs(stats.transport and stats.transport.changes or {}) do f.sentChanges[row]=true end
    f.sentRides={}
    for _,row in ipairs(stats.transport and stats.transport.rides or {}) do f.sentRides[row]=row.dwell or -1 end
    f.rounds,f.newTrips=stats.rounds or 0,{}
    f.faults,f.samples=stats.faults or 0,stats.samples or 0
    local report=PatchTools.BuildPortalReport and PatchTools:BuildPortalReport() or self:MapReport(true)
    f.close:ClearAllPoints()
    f.close:SetPoint("BOTTOM",self.db.mapTrace and 92 or 0,18)
    f.help:SetText(self:T("TRACE_PRIVATE"))
    f.url:SetText(url)
    if history and self.db.mapTrace then
        f.report:SetText(self:MapReport(true,true))
        f.url:SetText("/ptmaps transport history")
        f.help:SetText(self:T("TRANSIT_HISTORY"))
        f.done:Hide()
        f.close:SetPoint("BOTTOM",0,18)
    else f.report:SetText(report) end
    self.faultPending=nil
    f:SetScale(math.min(1,(UIParent:GetWidth()-20)/610,(UIParent:GetHeight()-20)/515))
    f:Show(); f.scroll:SetVerticalScroll(0); f.report:SetFocus(); f.report:HighlightText()
end
