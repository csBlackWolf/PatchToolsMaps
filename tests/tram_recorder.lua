local Maps={db={},version="test"}
local now,world,north,west=100,369,71,10
function GetTime() return now end
function GetBuildInfo() return "1.60.1","70938" end
function GetServerTime() return 123456 end
function UnitPosition() return north,west,0,world end
function GetUnitSpeed() return 0 end
function CreateFrame() return {SetScript=function(self,event,fn) self[event]=fn end} end
PatchTools={isForever=true,Print=function() end}
function Maps:T(key,...) return key end
assert(loadfile(MODULE_PATH))("PatchToolsMaps",Maps)
Maps:InstallTramRecorder()
assert(not Maps.tramRecorder.OnUpdate)
Maps:StartTramRecording()
local run=Maps.db.tramRecordings[1]
assert(run.status=="recording" and #run.samples==1 and run.build=="70938")
assert(run.samples[1].north==71 and run.samples[1].t==0)
Maps:StartTramRecording(); assert(#Maps.db.tramRecordings==1)
now=100.1; Maps.tramRecorder.OnUpdate(nil,.1); assert(#run.samples==1)
now=100.25; west=18; Maps.tramRecorder.OnUpdate(nil,.15)
assert(#run.samples==2 and run.samples[2].west==18 and run.samples[2].t==.25)
now=105; Maps.tramRecorder.OnUpdate(nil,4.75)
assert(#run.samples==3 and run.samples[3].t==5,"stalls must not fabricate catch-up positions")
world=nil; now=106; Maps:SampleTramRecording()
assert(run.samples[4].missing and run.samples[4].north==nil)
world=0; now=107; Maps:SampleTramRecording()
assert(run.status=="left-tram" and not Maps.tramRecorder.OnUpdate and not Maps.tramRecording)
Maps:StartTramRecording(); assert(#Maps.db.tramRecordings==1,"start outside the tram is rejected")
world=369; Maps:StartTramRecording(); local second=Maps.tramRecording
Maps:StopTramRecording(); assert(second.status=="stopped")
Maps:StartTramRecording(); local third=Maps.tramRecording
Maps.tramRecorder=nil; Maps.tramRecording=nil; Maps:InstallTramRecorder()
assert(third.status=="interrupted" and not Maps.tramRecorder.OnUpdate,"reload preserves rows without resuming")
Maps:StartTramRecording(); local fourth=Maps.tramRecording
now=now+1800; Maps:SampleTramRecording(); assert(fourth.status=="time-limit")
Maps:StartTramRecording(); Maps:StopTramRecording()
Maps:StartTramRecording(); assert(#Maps.db.tramRecordings==5 and not Maps.tramRecording,"never overwrite previous recordings")
print("PASS tram recorder: explicit start, real timestamps, gaps, exit, stop, reload and bounded storage")
