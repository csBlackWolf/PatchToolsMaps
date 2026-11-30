local Maps={db={tramTimerTest=true}}
local clock=0
function GetTime() return clock end
function Maps:T(key,...) return key..":"..table.concat({...},",") end
assert(loadfile(MODULE_PATH))("PatchToolsMaps",Maps)
local function sample(t,w,n,world)
    clock=t; Maps:ObserveTramTimer(t,n or 5,w,world or 369)
end
local function key(text) return text:match("^[^:]+") end
sample(0,-11); sample(1,-11); sample(2,-11)
sample(2.25,0); sample(2.5,12); assert(not Maps.tramTimerState.sync)
sample(2.75,24); assert(Maps.tramTimerState.sync.from==1455)
assert(key(Maps:GetTramTimerText())=="TRAM_TIMER_ARRIVE")
assert(Maps:GetTramTimerText():find("TRAM_TIMER_PARTIAL",1,true))
clock=62; assert(key(Maps:GetTramTimerText())=="TRAM_TIMER_DEPART")
clock=73; assert(key(Maps:GetTramTimerText(1453))=="TRAM_TIMER_ARRIVE","one car must not fabricate the opposite car after half a cycle")
clock=310; assert(key(Maps:GetTramTimerText())=="TRAM_TIMER_WAIT")
Maps.tramTimerState={}; sample(0,1000); sample(.25,1020); sample(.5,1040)
assert(not Maps.tramTimerState.sync,"joining mid-ride does not fabricate departure")
Maps.tramTimerState={}; sample(0,-11); sample(1,-11); sample(2,-11)
sample(2.25,-9); sample(2.5,-7); sample(2.75,-5)
assert(not Maps.tramTimerState.sync,"walking cannot synchronize")
Maps.tramTimerState={}; sample(0,2470); sample(1,2470); sample(2,2470)
sample(2.25,2450); sample(2.5,2430); sample(2.75,2410)
assert(Maps.tramTimerState.sync.from==1453)
sample(10,2400); assert(not Maps.tramTimerState.cars[1].sync)
Maps.tramTimerState={}
local t,w=0,-11
sample(t,w)
local function hold(seconds)
    for i=1,seconds*4 do t=t+.25; sample(t,w) end
end
local function travel(target,seconds)
    local origin=w
    for i=1,seconds*4 do t=t+.25; w=origin+(target-origin)*i/(seconds*4); sample(t,w) end
end
hold(2)
for i=1,3 do
    travel(2470,53.5); hold(14.75)
    travel(-11,55.25); hold(12.5)
end
local state=Maps.tramTimerState
assert(state.rides==6)
local first=state.cars[1]
assert(math.abs(first.rides[1455]-53.5)<.3 and math.abs(first.rides[1453]-55.25)<.3)
assert(math.abs(first.stops[1453]-14.75)<.3 and math.abs(first.stops[1455]-12.5)<.3)
assert(math.abs(first.cycle-(53.5+55.25+14.75+12.5))<.3,"full cycle measured from actual same-car departures")
local firstTime=first.sync.t
Maps:SelectTramTimerCar(2)
assert(Maps.tramTimerState.cars[1].sync.t==firstTime and not Maps.tramTimerState.cars[2].sync)
sample(t,-11); hold(2); travel(2470,57.5); hold(9.75); travel(-11,57.5); hold(10)
state=Maps.tramTimerState
assert(state.cars[1].sync.t==firstTime,"second car observations must not overwrite first clock")
assert(state.cars[2].sync and state.cars[2].rides[1455]~=state.cars[1].rides[1455])
local text=Maps:GetTramTimerText(1455)
assert(not text:find("TRAM_TIMER_PARTIAL",1,true),"both clocks now calibrated independently")
-- A nearby arrival from car 2 must win over a later one from car 1.
clock=1000
state.cars[1]={sync={from=1455,t=980,observed=1000},rides={},stops={},departures={}}
state.cars[2]={sync={from=1455,t=920,observed=1000},rides={},stops={},departures={}}
local text=Maps:GetTramTimerText(1455)
assert(text:find("TRAM_TIMER_ARRIVE:49",1,true),text)
Maps.db.tramTimerTest=false; assert(Maps:GetTramTimerText()=="")
print("PASS tram timer: independent car clocks, asymmetric legs/stops, measured full cycle, earliest arrival, no phantom second car")
