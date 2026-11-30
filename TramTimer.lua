local _, Maps = ...
local RIDE, DWELL, TTL = 58.85, 11, 300
local function Other(station) return station==1455 and 1453 or 1455 end
local function Prepare(state)
    state.cars=state.cars or {}
    state.selected=state.selected or 1
    local car=state.cars[state.selected]
    if not car then car={rides={},stops={},departures={}}; state.cars[state.selected]=car end
    return car
end
local function Station(west)
    if west<75 then return 1455 elseif west>2400 then return 1453 end
end
local function Finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end

function Maps:LogTramTimerEvent(kind,station,t,north,west)
    if type(self.db.tramTimerObservations)~="table" then self.db.tramTimerObservations={} end
    local log=self.db.tramTimerObservations
    local state=self.tramTimerState
    local car=Prepare(state)
    log[#log+1]={kind=kind,station=station,t=t,car=state.selected,north=north,west=west,
        ride=state.ride,dwell=state.dwell,cycle=car.cycle,version=self.version}
    if #log>256 then table.remove(log,1) end
end

-- Cars have separate explicitly selected clocks. Opposite directions do not
-- establish a phase relationship. Per-direction travel and per-station stops
-- are measured, as is a full same-station departure cycle when available.
function Maps:SelectTramTimerCar(id)
    if id~=1 and id~=2 then return end
    local old=self.tramTimerState or {}
    self.tramTimerState={cars=old.cars or {},selected=id}
    Prepare(self.tramTimerState)
    return self:T("TRAM_TIMER_CAR",id)
end

function Maps:ObserveTramTimer(now,north,west,world)
    local state=self.tramTimerState
    if not state then state={}; self.tramTimerState=state end
    local car=Prepare(state)
    if world~=369 or not Finite(north) or not Finite(west) then
        if world==nil or world==369 then car.sync=nil; state.sync=nil end
        state.last=nil; state.station=nil; state.stationSince=nil; state.candidate=nil; state.arrival=nil
        return
    end
    local last=state.last
    state.last={t=now,north=north,west=west}
    if not last then return end
    local dt=now-last.t
    if dt<=0 then return end
    if dt>2 or math.abs(north-last.north)>30 or math.abs(west-last.west)>150 then
        car.sync=nil; state.sync=nil; state.station=nil; state.stationSince=nil; state.candidate=nil; state.arrival=nil
        return
    end
    local delta=west-last.west
    local speed=math.abs(delta)/dt
    local station=Station(west)
    if station and speed<1 then
        if state.station~=station then state.station=station; state.stationSince=last.t end
        state.candidate=nil
        local sync=car.sync
        if sync and station~=sync.from and not sync.arrived and now-state.stationSince>=1 then
            local ride=state.stationSince-sync.t
            if ride>=40 and ride<=100 then
                state.ride=ride; car.rides[sync.from]=ride
                state.arrival={t=state.stationSince,station=station}
                sync.arrived=true; sync.observed=now
                state.rides=(state.rides or 0)+1
                self:LogTramTimerEvent("arrival",station,state.stationSince,north,west)
            end
        end
    elseif speed>15 then
        local candidate=state.candidate
        if not candidate and state.station and state.stationSince and last.t-state.stationSince>=1 then
            local direction=state.station==1455 and 1 or -1
            if delta*direction>0 then
                candidate={from=state.station,t=last.t,direction=direction,count=0}
                state.candidate=candidate
            end
        end
        if candidate then
            if delta*candidate.direction<=0 then state.candidate=nil
            else
                candidate.count=candidate.count+1
                if candidate.count>=3 then
                    local arrival=state.arrival
                    if arrival and arrival.station==candidate.from then
                        local dwell=candidate.t-arrival.t
                        if dwell>=3 and dwell<=45 then state.dwell=dwell; car.stops[candidate.from]=dwell end
                    end
                    state.arrival=nil
                    local prior=car.departures[candidate.from]
                    if prior then
                        local cycle=candidate.t-prior
                        if cycle>=100 and cycle<=400 then car.cycle=cycle end
                    end
                    car.departures[candidate.from]=candidate.t
                    car.sync={from=candidate.from,t=candidate.t,observed=now}
                    state.sync=car.sync
                    self:LogTramTimerEvent("departure",candidate.from,candidate.t,north,west)
                    state.station=nil; state.stationSince=nil; state.candidate=nil
                end
            end
        end
    elseif speed>1 then
        state.candidate=nil
        -- Walking before boarding cannot become an indefinitely armed trigger.
        if not station then state.station=nil; state.stationSince=nil end
    end
end

function Maps:GetTramTimerText(mapID)
    if not self.db.tramTimerTest then return "" end
    local state=self.tramTimerState or {}
    local stationID=mapID or state.station
    if not stationID and self.Transit and self.Transit.prev and self.Transit.prev.world==369 then
        local prev=self.Transit.prev
        stationID=prev.y<1230 and 1455 or 1453
    end
    if self.Transit and stationID then
        local estimate=self.Transit:TramText(stationID)
        if estimate then return estimate end
    end
    local active=Prepare(state)
    local now=GetTime()
    -- The labels stay neutral; the event must nevertheless belong to the
    -- station being viewed, or to the current ride's destination.
    local station=mapID==1453 and 1453 or mapID==1455 and 1455 or state.station
    if not station and active.sync then station=Other(active.sync.from) end
    if not station then return self:T("TRAM_TIMER_WAIT") end
    local bestArrival,bestDeparture,known
    known=0
    for _,car in pairs(state.cars) do
        local sync=car.sync
        if sync and now-sync.observed<=TTL then
            known=known+1
            local outbound=car.rides[sync.from] or RIDE
            local inbound=car.rides[Other(sync.from)] or RIDE
            local farStop=car.stops[Other(sync.from)] or DWELL
            local homeStop=car.stops[sync.from] or DWELL
            local cycle=car.cycle or outbound+inbound+farStop+homeStop
            local arrival=station==sync.from and cycle-homeStop or outbound
            local stop=station==sync.from and homeStop or farStop
            local phase=(now-sync.t)%cycle
            local remaining
            if phase>=arrival and phase<arrival+stop then
                remaining=arrival+stop-phase
                bestDeparture=not bestDeparture and remaining or math.min(bestDeparture,remaining)
            else
                remaining=(arrival-phase)%cycle
                bestArrival=not bestArrival and remaining or math.min(bestArrival,remaining)
            end
        end
    end
    -- Confirmed arrival of the selected car anchors its current stop at once.
    if state.arrival and state.arrival.station==station then
        local remaining=state.arrival.t+(active.stops[station] or DWELL)-now
        if remaining>0 then bestDeparture=not bestDeparture and remaining or math.min(bestDeparture,remaining) end
    end
    if known==0 then return self:T("TRAM_TIMER_WAIT") end
    local text=bestDeparture and self:T("TRAM_TIMER_DEPART",math.ceil(bestDeparture))
        or self:T("TRAM_TIMER_ARRIVE",math.ceil(bestArrival or 0))
    if known<2 then text=text.." "..self:T("TRAM_TIMER_PARTIAL") end
    return text
end

function Maps:InstallTramTimer()
    if self.tramTimerDriver then return end
    if self.db.tramTimerTest==nil then self.db.tramTimerTest=true end
    self.tramTimerState={}
    local frame=CreateFrame("Frame")
    self.tramTimerDriver=frame
    local elapsed=0
    frame:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<.25 then return end
        elapsed=elapsed%.25
        if self.db.tramTimerTest and type(UnitPosition)=="function" then
            local ok,north,west,_,world=pcall(UnitPosition,"player")
            if ok then self:ObserveTramTimer(GetTime(),north,west,world)
            else self:ObserveTramTimer(GetTime(),nil,nil,nil) end
        end
    end)
end
