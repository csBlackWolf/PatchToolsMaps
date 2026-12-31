local _, Maps = ...
local Transit = {}
Maps.Transit = Transit
local TTL = 1800

local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end

function Transit:Accept(id, observed, phase, period, lane, now, own, channel)
    local route=self.routes[id]
    if not route or not finite(observed) or not finite(now) or observed>now+2 or now-observed>TTL
        or not finite(phase) or phase<0 or phase>=route.period or not finite(period)
        or period<route.period*.65 or period>route.period*1.35 or not finite(lane) or math.abs(lane)>150 then return end
    if route.kind=="tram" and math.abs(period-route.period)>.01 then return end
    local prev=self.clocks[id]
    if prev and (prev.t>=observed or (not own and prev.own and now-prev.t<90)) then return end
    self.clocks[id]={t=observed,phase=phase,period=period,lane=lane,own=own}
    if Maps.db.mapTrace and channel~="Restore" then
        Maps:CheckMap(own and "OwnClock" or "PTMClock")
        Maps:RecordTransport(id,self.clocks[id],channel,now)
    end
    return true
end

function Transit:LocalPhase(id,now)
    local c=self.clocks[id]
    if not c or now-c.t>TTL or c.t>now+2 then return end
    local scale=self.routes[id].period/c.period
    return (c.phase+(now-c.t)*scale)%self.routes[id].period,scale,c.lane
end

function Transit:Phase(id,now)
    local phase,scale,lane=self:ImportedPhase(id,now)
    if phase then return phase,scale,lane,self.imported[id] end
    phase,scale,lane=self:LocalPhase(id,now)
    return phase,scale,lane,self.clocks[id]
end

function Transit:Position(id,phase)
    local points=self.routes[id].points
    local lo,hi=1,#points
    while lo<hi do
        local mid=math.floor((lo+hi+1)/2)
        if points[mid][1]<=phase then lo=mid else hi=mid-1 end
    end
    local a,b=points[lo],points[lo+1] or points[lo]
    if a[2]~=b[2] then return end
    local f=b[1]>a[1] and (phase-a[1])/(b[1]-a[1]) or 0
    return a[2],a[3]+(b[3]-a[3])*f,a[4]+(b[4]-a[4])*f
end

function Transit:Wait(id,stop,now)
    local wait,at=self:ImportedPhase(id,now,stop)
    if wait then return wait,at,self.imported[id] end
    local phase,scale=self:LocalPhase(id,now)
    if not phase then return end
    local after=(phase-stop[1])%self.routes[id].period
    if after<stop[2] then return (stop[2]-after)/scale,true,self.clocks[id] end
    return (self.routes[id].period-after)/scale,false,self.clocks[id]
end

function Transit:BuildGates()
    self.gates={}
    for id,route in pairs(self.routes) do
        for _,index in ipairs(route.gates) do
            local a,b=route.points[index-1],route.points[index]
            local dx,dy=b[3]-a[3],b[4]-a[4]
            local len=math.sqrt(dx*dx+dy*dy)
            if a[2]==b[2] and len>0 and b[1]>a[1] then
                local world=a[2]
                self.gates[world]=self.gates[world] or {}
                table.insert(self.gates[world],{id=id,x=(a[3]+b[3])/2,y=(a[4]+b[4])/2,
                    dx=dx/len,dy=dy/len,phase=(a[1]+b[1])/2})
            end
        end
    end
end

function Transit:Sample(t,x,y,world)
    local prev=self.prev
    self.prev=nil
    if not prev or prev.world~=world or t-prev.t>1 or t<=prev.t then self.ride=nil end
    if not finite(x) or not finite(y) or not self.gates[world] then return end
    if world==369 or Maps.tramSample then Maps:SampleTram(self,prev,t,x,y,world) end
    self.prev={t=t,x=x,y=y,world=world}
    if not prev or prev.world~=world then return end
    local dt=t-prev.t
    if dt<=0 or dt>2 then return end
    local dx,dy=x-prev.x,y-prev.y
    local distance=math.sqrt(dx*dx+dy*dy)
    if self.ride then self:ObserveArrival(t,x,y,world,dt,distance) end
    if distance<dt*12 or distance>dt*65 then return end
    local best,fraction,miss,ambiguous
    for _,g in ipairs(self.gates[world]) do
        local tram=world==369
        if not tram or (math.abs(x-4)<20 and g.id==1 or math.abs(x-4)>=20 and g.id==2) then
            local forward=dx*g.dx+dy*g.dy
            local past=(x-g.x)*g.dx+(y-g.y)*g.dy
            if forward>distance*.94 and past>=0 and past<forward then
                local side=tram and 0 or math.abs((x-g.x-dx*past/forward)*g.dy-(y-g.y-dy*past/forward)*g.dx)
                if side<22 then
                    if best and best.id~=g.id and math.abs(side-miss)<5 then ambiguous=true end
                    if not best or side<miss then best,fraction,miss=g,past/forward,side end
                end
            end
        end
    end
    if not best or ambiguous then return end
    local stamp=t-fraction*dt
    local route=self.routes[best.id]
    local previous=best.last
    best.last=stamp
    local old=self.clocks[best.id]
    local period=old and old.period or route.period
    if world~=369 and previous then
        local measured=stamp-previous
        if measured>route.period*.65 and measured<route.period*1.35 then period=measured end
    end
    if self:Accept(best.id,stamp,best.phase,period,world==369 and x or 0,t,true) and self.Announce then
        if Maps.db.mapTrace and world~=369 then Maps:CheckTransferGate(best.id,stamp,best.phase,world) end
        if Maps.db.mapTrace or (Maps.db.shareArrivals and Maps.db.transportSync~=false) then
            self.ride={id=best.id,world=world,t=t,moving=t}
        end
        self:Announce(best.id)
    end
end
