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
function Maps:RecordMapMetric(key,start)
    if not self.db or not self.db.mapTrace then return end
    local stats=Stats(self)
    local row=stats[key] or {n=0,total=0,max=0}
    stats[key]=row
    row.n=row.n+1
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

function Maps:MapReport()
    if not self.db.mapTrace then return "" end
    local stats=Stats(self)
    local lines={"PatchToolsMaps "..self.version.." / "..(PatchTools.isForever and "Forever" or "Era")}
    local _,build=GetBuildInfo()
    lines[#lines+1]="Build "..(tonumber(build) or 0).." / BugGrabber "..(BugGrabber and "yes" or "no")
    for _,key in ipairs({"Refresh","Terrain","Transport","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","LuaErrors"}) do
        local row=stats[key]
        local line=key.." n="..(row and row.n or 0)
        if row and row.max>0 then line=line..(" avg=%.3f ms max=%.3f ms"):format(row.total/row.n,row.max) end
        lines[#lines+1]=line
    end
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
local url="https://github.com/csBlackWolf/PatchTools/issues/new/choose"

function Maps:ClearMapTrace()
    self.db.mapStats=nil
    self.tripStarts=nil
    if self.traceWindow then
        self.traceWindow:Hide()
        self.traceWindow.report:SetText("")
    end
end

-- Parse only known source files. Never store raw error messages, stacks or locals.
local allowed={}
for name in ("Actions CombatPins Core DeferredPinInput EntranceIcons Forever Frame Locales MapTrace Nova Opacity Options OverlayData Places Reveal Terrain TerrainGeometry TramRecorder TramTimer Transit TransitComm TransitMapUtils TransitPins Window ZoneFollow Zoom"):gmatch("%S+") do
    allowed[name]=true
end
function Maps:TraceLuaError(entry)
    if not self.db.mapTrace or type(entry)~="table" then return end
    local function source(text)
        if (issecretvalue and issecretvalue(text)) or type(text)~="string" then return end
        local file,line=text:match("PatchToolsMaps[/\\](%w+)%.lua:%s*(%d+)")
        if allowed[file] and #line<=6 then return file,tonumber(line) end
    end
    local file,line=source(entry.message)
    if not file then file,line=source(entry.stack) end
    if not file then return end
    self:RecordMapMetric("LuaErrors")
    local stats=Stats(self)
    stats.errors=stats.errors or {}
    for _,fault in ipairs(stats.errors) do
        if fault.file==file and fault.line==line then fault.count=fault.count+1; return end
    end
    if #stats.errors<10 then table.insert(stats.errors,{file=file,line=line,count=1}) end
end

function Maps:RemindMapTrace()
    if not self.db.mapTrace or not DEFAULT_CHAT_FRAME or InCombatLockdown() then return end
    local stats=Stats(self)
    local now=GetServerTime()
    if now<(stats.nextNotice or 0) then return end
    if (stats.faults or 0)<=(stats.reportedFaults or 0)
        and (stats.rounds or 0)<=(stats.reportedRounds or 0)
        and (stats.samples or 0)-(stats.reportedSamples or 0)<10000 then return end
    stats.nextNotice=now+86400
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100PatchToolsMaps|r "..self:T("TRACE_READY")..
        " |H"..link.."|h|cff44ff99["..self:T("TRACE_LINK").."]|r|h")
end

function Maps:InstallMapTrace()
    if self.traceDriver or not EventRegistry or not EventRegistry.RegisterCallback then return end
    local driver=CreateFrame("Frame")
    self.traceDriver=driver
    EventRegistry:RegisterCallback("SetItemRef",function(_,target)
        if not (issecretvalue and issecretvalue(target)) and target==link then self:OpenMapTrace() end
    end,driver)
    EventRegistry:RegisterCallback("BugGrabber.BugGrabbed",function(_,id)
        if not self.db.mapTrace or not BugGrabber or not BugGrabber.GetErrorByID then return end
        local ok,entry=pcall(BugGrabber.GetErrorByID,BugGrabber,id)
        if ok then self:TraceLuaError(entry) end
    end,driver)
    if C_Timer and C_Timer.NewTicker and GetServerTime then
        self.traceTicker=C_Timer.NewTicker(30,function() self:RemindMapTrace() end)
    end
end

function Maps:OpenMapTrace()
    if not self.db.mapTrace then return end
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
            l:SetPoint("TOP",0,y); l:SetWidth(560); l:SetText(self:T(key))
        end
        label("TRACE_WINDOW",-16,"GameFontNormalLarge")
        label("TRACE_HELP",-48,"GameFontHighlightSmall")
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
        f.url=field(-90,30,false)
        f.scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        f.scroll:SetPoint("TOPLEFT",20,-130); f.scroll:SetSize(542,315)
        f.report=field(0,315,true)
        f.report:ClearAllPoints(); f.report:SetWidth(540)
        f.scroll:SetScrollChild(f.report)
        f.report:SetScript("OnTextChanged",function() f.scroll:UpdateScrollChildRect() end)
        local function button(key,x,fn)
            local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
            b:SetPoint("BOTTOM",x,18); b:SetSize(170,26); b:SetText(self:T(key)); b:SetScript("OnClick",fn)
            return b
        end
        f.done=button("TRACE_DONE",-95,function()
            if self.db.mapTrace then
                local stats=Stats(self)
                stats.reportedFaults,stats.reportedSamples=f.faults,f.samples
                stats.reportedRounds=f.rounds
                -- Retire only the samples shown, leaving later measurements intact.
                stats.trips=f.newTrips
                stats.nextNotice=GetServerTime()+86400
            end
            f:Hide()
        end)
        button("TRACE_CLOSE",95,function() f:Hide() end)
        f:SetScript("OnHide",function() f.report:ClearFocus(); f.url:ClearFocus() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"PatchToolsMapsTraceWindow") end
    end
    local stats=Stats(self)
    f.rounds,f.newTrips=stats.rounds or 0,{}
    f.faults,f.samples=stats.faults or 0,stats.samples or 0
    f.url:SetText(url); f.report:SetText(self:MapReport())
    f:SetScale(math.min(1,(UIParent:GetWidth()-20)/610,(UIParent:GetHeight()-20)/515))
    f:Show(); f.scroll:SetVerticalScroll(0); f.report:SetFocus(); f.report:HighlightText()
end
