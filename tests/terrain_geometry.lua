local G=assert(loadfile(MODULE_PATH))()
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." != "..tostring(b)) end
local size=1600/3
local b={north=0,south=-size,west=0,east=-size}
local rows=G.Plan({{x=32,y=32,id=123},{x=33,y=32,id=124}},b,1002,668)
assert(#rows==1);local r=rows[1]
assert(r.id==123);near(r.x,0);near(r.y,0);near(r.width,1002);near(r.height,668)
near(r.u0,0);near(r.u1,1);near(r.v0,0);near(r.v1,1)
local crop={north=-size/4,south=-size*3/4,west=-size/4,east=-size*3/4}
r=G.Plan({{x=32,y=32,id=123}},crop,600,400)[1]
near(r.x,0);near(r.y,0);near(r.width,600);near(r.height,400)
near(r.u0,.25);near(r.u1,.75);near(r.v0,.25);near(r.v1,.75)
local bounds={north=size,south=-size,west=size,east=-size}
rows=G.Plan({{x=31,y=31,id=1},{x=32,y=31,id=2},{x=31,y=32,id=3},{x=32,y=32,id=4}},bounds,800,600)
assert(#rows==4);near(rows[4].x,400);near(rows[4].y,300);near(rows[4].width,400)
assert(#G.Plan({},b,100,100)==0)
assert(#G.Plan({{x=32,y=32,id=123}},b,0,100)==0)
assert(#G.Plan({{x=32,y=32,id=123}},b,0/0,100)==0)
assert(#G.Plan({{x=32,y=32,id=123}},{north=0,south=0,west=0,east=-size},100,100)==0)
assert(#G.Plan({{x=32,y=32,id=0},{x=0/0,y=32,id=1},{x=64,y=32,id=2}},b,100,100)==0)
assert(b.north==0);assert(rows[4].id==4)
local quad={.1,.2,.2,.8,.7,.1,.8,.7}
r=G.Plan({{id=456,quad=quad,uv={0,.75,.25,1}}},b,1000,600)[1]
assert(r and r.quad);near(r.x,100);near(r.y,60);near(r.width,700);near(r.height,420)
near(r.u1,.75);near(r.v0,.25)
assert(quad[1]==.1,'planning must not modify catalog coordinates')
assert(#G.Plan({{id=456,quad={0,0,0,1,1,0,1,0/0}}},b,100,100)==0)
assert(#G.Plan({{id=456,quad=quad,uv={0,2,0,1}}},b,100,100)==0)
print("terrain geometry contract passed")
