local _, Maps = ...
local INTERVAL, MAX_ROWS, MAX_RUNS = .25, 7200, 5
local function Finite(value)
    return type(value)=="number" and value==value and math.abs(value)<math.huge
end
local function Position()
    if type(UnitPosition)~="function" then return end
    local ok,north,west,z,world=pcall(UnitPosition,"player")
    if ok then return north,west,z,world end
end

function Maps:StopTramRecording(reason)
    local run=self.tramRecording
    if not run then return end
    run.duration=math.max(0,GetTime()-self.tramRecordingStart)
    run.status=reason or "stopped"
    self.tramRecording=nil
    self.tramRecorder:SetScript("OnUpdate",nil)
    if PatchTools and PatchTools.Print then PatchTools:Print(self:T("TRAM_RECORD_STOP",#run.samples,run.duration,run.status)) end
end

function Maps:SampleTramRecording()
    local run=self.tramRecording
    if not run then return end
    if GetTime()-self.tramRecordingStart>=1800 then self:StopTramRecording("time-limit"); return end
    local north,west,z,world=Position()
    if world and world~=369 then self:StopTramRecording("left-tram"); return end
    local row={t=math.max(0,GetTime()-self.tramRecordingStart),world=world}
    if world==369 and Finite(north) and Finite(west) then
        row.north,row.west=north,west
        row.z=Finite(z) and z or nil
        if type(GetUnitSpeed)=="function" then
            local ok,speed=pcall(GetUnitSpeed,"player")
            if ok and Finite(speed) then row.speed=speed end
        end
    else row.missing=true end
    run.samples[#run.samples+1]=row
    run.duration=row.t
    if #run.samples>=MAX_ROWS then self:StopTramRecording("sample-limit") end
end

function Maps:StartTramRecording()
    if self.tramRecording then return self:T("TRAM_RECORD_RUNNING") end
    local north,west,_,world=Position()
    if world~=369 or not Finite(north) or not Finite(west) then return self:T("TRAM_RECORD_LOCATION") end
    local recordings=self.db.tramRecordings
    if #recordings>=MAX_RUNS then return self:T("TRAM_RECORD_FULL") end
    local _,build=GetBuildInfo()
    local run={schema=1,status="recording",interval=INTERVAL,samples={},version=self.version,build=build,
        client=PatchTools.isForever and "forever" or "era"}
    if type(GetServerTime)=="function" then run.startedAt=GetServerTime() end
    recordings[#recordings+1]=run
    self.tramRecording,self.tramRecordingStart=run,GetTime()
    local elapsed=0
    self.tramRecorder:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=INTERVAL then
            -- No invented catch-up samples after a stall or loading screen.
            elapsed=elapsed%INTERVAL
            self:SampleTramRecording()
        end
    end)
    self:SampleTramRecording()
    return self:T("TRAM_RECORD_START")
end

function Maps:TramRecordingCommand(action)
    local message
    if action=="car 1" or action=="car 2" then
        message=self:SelectTramTimerCar(tonumber(action:sub(-1)))
    elseif action=="timer off" then
        self.db.tramTimerTest=false; self.tramTimerState={}; message=self:T("TRAM_TIMER_OFF")
    elseif action=="timer on" then
        self.db.tramTimerTest=true; self.tramTimerState={}; message=self:T("TRAM_TIMER_ON")
    elseif action=="timer" then
        local state=self.tramTimerState or {}
        PatchTools:Print(self:GetTramTimerText())
        local car=state.cars and state.cars[state.selected or 1]
        message=self:T("TRAM_TIMER_MODEL",state.selected or 1,state.ride or 58.85,state.dwell or 11,car and car.cycle or 0)
    elseif action=="start" then message=self:StartTramRecording()
    elseif action=="stop" then
        if self.tramRecording then self:StopTramRecording(); return end
        message=self:T("TRAM_RECORD_IDLE")
    elseif action=="status" or action=="" then
        local runs=self.db.tramRecordings
        local last=runs[#runs]
        message=last and self:T("TRAM_RECORD_STATUS",#runs,last.status,#last.samples,last.duration or 0)
            or self:T("TRAM_RECORD_IDLE")
    else message=self:T("TRAM_RECORD_HELP") end
    PatchTools:Print(message)
end

function Maps:InstallTramRecorder()
    if self.tramRecorder then return end
    if type(self.db.tramRecordings)~="table" then self.db.tramRecordings={} end
    for _,run in ipairs(self.db.tramRecordings) do
        if run.status=="recording" then run.status="interrupted" end
    end
    self.tramRecorder=CreateFrame("Frame")
    -- Recording is explicitly started, works with the map closed, and is never
    -- automatically resumed after reload. SavedVariables persist on logout/reload.
end
