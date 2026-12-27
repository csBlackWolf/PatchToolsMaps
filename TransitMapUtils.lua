local _, Maps = ...
local T=Maps.Transit

-- MapUtils wire ID -> PTM route, source period, arrivals in PTM stop order.
-- Dwell defaults to 60 s. No match for the split Feathermoon stop (8).
local common={
    [1]={302,356.2883636,{0,191.139}},
    [2]={285,303.4671354,{138.314,0}},
    [3]={301,335.2982692,{155.978,0}},
    [4]={241,350.8233331,{0,166.808}},
    [6]={292,329.3162968,{0,164.003}},
    [7]={293,316.2541988,{0,164.465}},
    [9]={1,143.3335604,{0,70.7352},{12.1,13.95},4.5},
    [10]={2,143.3335604,{0,72.5817},{13.95,12.1},-45.4},
}
local era={[5]={295,295.5810628,{0,156.085}}}
local forever={
    [5]={11167,486.226,{0,202.265,345.796},{60,60.011,59.201}},
    [11]={11616,246.5,{135.092,17.469},{59.999,59.636}},
    [12]={11457,379.044,{215.608,0},{62.815,62.312}},
    [13]={11398,358.8,{191.433,0},{62.815,62.312}},
    [14]={11391,271.4125,{133.442,0}},
}

local function mapUtilsLoaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("MapUtils")
end

function T:ListenMapUtils()
    if mapUtilsLoaded() then return end
    if not GetChannelName or not JoinTemporaryChannel or GetChannelName("MapUtils")~=0 then return end
    if GetTime()<(self.nextListen or 0) then return end
    self.nextListen=GetTime()+300
    local ok,joined=pcall(JoinTemporaryChannel,"MapUtils")
    self.joinedMU=ok and joined~=false
end

function T:StopMapUtils()
    self.imported=nil
    if self.joinedMU and LeaveChannelByName and not mapUtilsLoaded() then
        LeaveChannelByName("MapUtils")
    end
    self.joinedMU,self.nextListen=nil,nil
end

-- Never retain the sender, persist a sample or relay it to PTM.
local function muEvent(key)
    if Maps.db.mapTrace then Maps:CheckMap(key) end
end

function T:ReceiveMapUtils(msg,sender,dist)
    if sender==self.me or sender==self.fullName or Maps.db.transportSync==false or type(msg)~="string"
        or type(sender)~="string" or msg:sub(1,2)~="T!" then return end
    muEvent("MUReceived")
    if #msg>255 or #msg<4 then return muEvent("MUMalformed") end
    if msg:sub(1,3)~=(PatchTools.isForever and "T!f" or "T!e") then return muEvent("MUFlavor") end
    local realm=sender:match("^[^-]+%-(.+)$")
    if realm and realm~=self.scope:match(":(.+)$") then return muEvent("MURealm") end
    local now=self:Now()
    local extra=PatchTools.isForever and forever or era
    local entries=0
    for part in msg:sub(4):gmatch("[^;]+") do
        entries=entries+1
        local key,p,t=part:match("^(%d+),(%d+),(%d+)$")
        local spec=common[tonumber(key)] or extra[tonumber(key)]
        if not key then muEvent("MUMalformed")
        elseif not spec or not self.routes[spec[1]] then muEvent("MURoute")
        else
            local id=spec[1]
            p,t=tonumber(p)/1000,tonumber(t)
            local old=self.imported and self.imported[id]
            if p>=spec[2] then muEvent("MUOffset")
            elseif now-t>1800 then muEvent("MUExpired")
            elseif t>now+2 then muEvent("MUFuture")
            elseif old and old.t>=t then muEvent("MUOld")
            else
                self.imported=self.imported or {}
                self.imported[id]={spec=spec,t=t,p=p}
                muEvent("MUAccepted")
                if Maps.db.mapTrace then Maps:RecordTransport(id,self.imported[id],dist,now) end
            end
        end
    end
    if entries==0 then muEvent("MUMalformed") end
end

-- Keep source times for countdowns. Interpolate each leg separately so
-- differences between route models cannot move a docked vessel out to sea.
function T:ImportedPhase(id,now,requested,sample)
    local c=sample or (self.imported and self.imported[id])
    if not c or Maps.db.transportSync==false or now-c.t>1800 or c.t>now+2 then return end
    local spec,route=c.spec,self.routes[id]
    local period,arrival,dwell=spec[2],spec[3],spec[4]
    local index,elapsed
    for i,a in ipairs(arrival) do
        local dt=(now-c.p-a)%period
        if requested==route.stops[i] then
            local stay=dwell and dwell[i] or 60
            if dt<stay then return stay-dt,true end
            return period-dt,false
        end
        if not elapsed or dt<elapsed then index,elapsed=i,dt end
    end
    if requested then return end
    local stop=route.stops[index]
    local stay=dwell and dwell[index] or 60
    local start,scale=stop[1],stop[2]/stay
    if elapsed>=stay then
        local nextIndex=index%#arrival+1
        local duration=(arrival[nextIndex]-arrival[index])%period-stay
        start=start+stop[2]
        scale=((route.stops[nextIndex][1]-start)%route.period)/duration
        elapsed=elapsed-stay
    end
    return (start+elapsed*scale)%route.period,scale,spec[5] or 0
end

-- A continuous ride must cross a known checkpoint, move into a matching
-- platform and stand still there. Never convert a predicted crossing time
-- into a shared observation. MapUtils itself handles sending if installed.
function T:ObserveArrival(t,x,y,world,dt,distance)
    local ride=self.ride
    if not ride then return end
    if world~=ride.world or t-ride.t>60 or distance>65*dt then
        self.ride=nil
        return
    end
    if distance>dt*.15 then
        ride.moving=t
        ride.still=nil
        return
    end
    if not ride.moving then self.ride=nil; return end
    ride.still=ride.still or (t-dt/2)
    if t-ride.still<2 then return end
    self.ride=nil
    local id=ride.id
    local route=self.routes[id]
    local stamp=ride.still
    for i,stop in ipairs(route.stops) do
        local pt=route.points[stop[3]]
        local dx,dy=x-(world==369 and (id==1 and 4.5 or -45.4) or pt[3]),y-pt[4]
        if pt[2]==world and dx*dx+dy*dy<35*35 then
            if Maps.db.mapTrace then Maps:RecordArrival(id,i,stamp,route.period) end
            if Maps.db.transportSync~=false and Maps.db.shareArrivals and self.net then
                self:ShareArrival(id,i,stamp)
            end
            return
        end
    end
end

function T:ShareArrival(id,index,stamp)
    local extra=PatchTools.isForever and forever or era
    local function send(key,spec)
        if spec[1]~=id then return end
        local offset=(stamp-spec[3][index])%spec[2]
        self.imported=self.imported or {}
        self.imported[id]={spec=spec,t=stamp,p=offset,own=true}
        if Maps.db.mapTrace then Maps:RecordTransport(id,self.imported[id],"Local",self:Now()) end
        if mapUtilsLoaded() or not GetChannelName then return end
        local channel=GetChannelName("MapUtils")
        if type(channel)~="number" or channel<=0 then return end
        self.muSent=self.muSent or {}
        if stamp-(self.muSent[id] or -600)<600 then return end
        self.muSent[id]=stamp
        local body=("T!%s%d,%d,%d"):format(PatchTools.isForever and "f" or "e",
            key,math.floor(offset*1000),math.floor(stamp))
        C_ChatInfo.SendAddonMessage("MapUtils",body,"CHANNEL",tostring(channel))
    end
    for key,spec in pairs(common) do send(key,spec) end
    for key,spec in pairs(extra) do send(key,spec) end
end
