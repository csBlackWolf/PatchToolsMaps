local _, Maps = ...
local T=Maps.Transit
local PREFIX,CHANNEL="PTMTransit1","PatchToolsTransit"
local allowed={CHANNEL=true,GUILD=true,PARTY=true,RAID=true,INSTANCE_CHAT=true,WHISPER=true}

local function channelNumber()
    local n=GetChannelName and GetChannelName(CHANNEL)
    return type(n)=="number" and n>0 and tostring(n) or nil
end

-- Alpha .25 used flavor:build:realm in both saved data and messages.
local function stableScope(scope)
    if type(scope)~="string" then return end
    return (scope:gsub("^([^:]+):%d+:([^:]+)$","%1:%2"))
end

function T:Now()
    return GetTime()+self.epoch
end

function T:Send(body,dist,target)
    if Maps.db.transportSync==false or not self.net then return end
    C_ChatInfo.SendAddonMessage(PREFIX,self.scope.."|"..body,dist,target)
end

function T:Broadcast(body)
    local n=channelNumber()
    if n then self:Send(body,"CHANNEL",n) end
    if IsInGuild and IsInGuild() then self:Send(body,"GUILD") end
    if IsInGroup and IsInGroup() then
        local group=LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT"
            or IsInRaid() and "RAID" or "PARTY"
        self:Send(body,group)
    end
end

function T:Packet(id)
    local c=self.clocks[id]
    return ("D|%d|%.2f|%.2f|%.3f|%.1f"):format(id,c.t,c.phase,c.period,c.lane)
end

function T:Announce(id)
    if not self.net or Maps.db.transportSync==false then return end
    local now=GetTime()
    if now-(self.lastSent[id] or -100)<20 then return end
    self.lastSent[id]=now
    self:Broadcast(self:Packet(id))
end

function T:Receive(prefix,msg,dist,sender)
    if issecretvalue and (issecretvalue(prefix) or issecretvalue(msg) or issecretvalue(dist) or issecretvalue(sender)) then return end
    if prefix=="MapUtils" then
        if allowed[dist] and dist~="WHISPER" then self:ReceiveMapUtils(msg,sender,dist) end
        return
    end
    if prefix~=PREFIX or not allowed[dist] or Maps.db.transportSync==false or type(msg)~="string" or #msg>240 then return end
    local scope,body=msg:match("^([^|]+)|(.+)$")
    if stableScope(scope)~=self.scope or not sender or sender==self.me or sender==self.fullName then return end
    if body=="Q" and dist~="WHISPER" then
        if GetTime()<(self.replyAfter[dist] or 0) then return end
        self.replyAfter[dist]=GetTime()+30
        for id in pairs(self.routes) do
            if self:LocalPhase(id,self:Now()) then self.pending[id]=GetTime()+1+math.random()*4 end
        end
    elseif body=="V?" and dist=="WHISPER" then
        -- A directed compatibility query. The developer-only UI consumes the reply.
        if GetTime()>=(self.versionAfter or 0) then
            self.versionAfter=GetTime()+1
            self:Send("V|"..Maps.version,"WHISPER",sender)
        end
    else
        local id,t,p,period,lane=body:match("^D|(%d+)|([%d%.]+)|([%d%.]+)|([%d%.]+)|([%-%d%.]+)$")
        if id then
            id,t=tonumber(id),tonumber(t)
            local accepted=self:Accept(id,t,tonumber(p),tonumber(period),tonumber(lane),self:Now(),false,dist)
            local known=self.clocks[id]
            if accepted or (known and known.t==t) then self.pending[id]=nil end
        end
    end
end

function T:NetworkTick()
    if not self.net or Maps.db.transportSync==false then return end
    local now=GetTime()
    if now>=self.queryAt then
        local joined=channelNumber()
        if not joined and JoinTemporaryChannel then JoinTemporaryChannel(CHANNEL) end
        self:ListenMapUtils()
        self:Broadcast("Q")
        self.queryAt=now+(joined and 300 or 30)
    end
    for id,due in pairs(self.pending) do
        if due<=now then
            self.pending[id]=nil
            if self:LocalPhase(id,self:Now()) then self:Broadcast(self:Packet(id)) end
            break
        end
    end
end

function Maps:SetTransportSync(enabled)
    self.db.transportSync=enabled
    T.pending={}
    if not enabled then T.ride=nil; T:StopMapUtils() end
    if enabled then T.queryAt=0
    elseif channelNumber() and LeaveChannelByName then LeaveChannelByName(CHANNEL) end
end

function Maps:TransportCommand(action)
    if action=="sync on" or action=="sync off" then
        self:SetTransportSync(action=="sync on")
        self:UpdateOptions()
    end
    if action=="history" then return self:OpenMapTrace(true) end
    local known,total=0,0
    for id in pairs(T.routes) do
        total=total+1
        if T:Phase(id,T:Now()) then known=known+1 end
    end
    PatchTools:Print(self:T("TRANSIT_STATUS",known,total,self.db.transportSync==false and self:T("TRANSIT_OFF") or self:T("TRANSIT_ON")))
end

function Maps:InstallTransit()
    if self.db.transportSync==nil then self.db.transportSync=true end
    if self.db.transportPins==nil then self.db.transportPins=true end
    if T.driver or not GetServerTime then return end
    local flavor=PatchTools.isForever and "forever" or "era"
    local realm=GetNormalizedRealmName() or GetRealmName()
    T.scope=flavor..":"..realm
    T.epoch=GetServerTime()-GetTime()
    T.routes=self.transportCatalog[flavor]
    T.clocks={}
    if type(self.db.transportClocks)~="table" then self.db.transportClocks={} end
    local now=T:Now()
    for scope,saved in pairs(self.db.transportClocks) do
        if stableScope(scope)==T.scope then
            if type(saved)=="table" then
                for id in pairs(T.routes) do
                    local c=saved[id]
                    if type(c)=="table" then T:Accept(id,c.t,c.phase,c.period,c.lane,now,c.own==true,"Restore") end
                end
            end
            if scope~=T.scope then self.db.transportClocks[scope]=nil end
        end
    end
    self.db.transportClocks[T.scope]=T.clocks
    T:BuildGates()
    T.driver=CreateFrame("Frame")
    T.net=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage
    T.lastSent,T.replyAfter,T.pending={},{},{}
    T.me=UnitName("player")
    T.fullName=T.me.."-"..realm
    T.queryAt=GetTime()+8+math.random()*8
    if T.net then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        C_ChatInfo.RegisterAddonMessagePrefix("MapUtils")
        T.driver:RegisterEvent("CHAT_MSG_ADDON")
    end
    if PatchTools.isForever then pcall(T.driver.RegisterEvent,T.driver,"SHARD_TRANSFER") end
    T.driver:SetScript("OnEvent",function(_,event,...)
        if event=="SHARD_TRANSFER" then
            T.prev,T.ride=nil,nil
            self.tripStarts=nil
            if self.db.mapTrace then self:RecordTransportTransfer() end
        elseif event=="CHAT_MSG_ADDON" then T:Receive(...) end
    end)
    local elapsed=0
    T.driver:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<.5 then return end
        elapsed=0
        local speed=GetUnitSpeed("player")
        if (issecretvalue and issecretvalue(speed)) or type(speed)~="number" or speed>1
            or UnitOnTaxi("player") or IsSwimming() then T.prev=nil
        else
            local x,y,_,world=UnitPosition("player")
            if issecretvalue and (issecretvalue(x) or issecretvalue(y) or issecretvalue(world)) then T.prev=nil
            else T:Sample(T:Now(),x,y,world) end
        end
        T:NetworkTick()
        local start=self.db.mapTrace and debugprofilestop and debugprofilestop()
        T:Draw()
        if start then self:RecordMapMetric("Transport",start) end
    end)
end
