local G={}
local size=1600/3
local function Finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function Integer(n,low,high)
    return Finite(n) and n>=low and n<=high and n==math.floor(n)
end
function G.Plan(tiles,bounds,width,height)
    local result={}
    if type(tiles)~="table" or type(bounds)~="table" or not Finite(width) or not Finite(height)
        or width<=0 or height<=0 then return result end
    local north,south,west,east=bounds.north,bounds.south,bounds.west,bounds.east
    if not (Finite(north) and Finite(south) and Finite(west) and Finite(east))
        or north<=south or west<=east then return result end
    for _,tile in ipairs(tiles) do
        if type(tile)=="table" and type(tile.quad)=="table" and #tile.quad==8 and Integer(tile.id,1,4294967295) then
            local q,valid={},true
            for i=1,8 do
                if not Finite(tile.quad[i]) or math.abs(tile.quad[i])>10 then valid=false; break end
                q[i]=tile.quad[i]*(i%2==1 and width or height)
            end
            if valid then
                local l=math.min(q[1],q[3],q[5],q[7]); local r=math.max(q[1],q[3],q[5],q[7])
                local t=math.min(q[2],q[4],q[6],q[8]); local b=math.max(q[2],q[4],q[6],q[8])
                if r>l and b>t and r>0 and b>0 and l<width and t<height then
                    local uv=tile.uv or {0,1,0,1}
                    if Finite(uv[1]) and Finite(uv[2]) and Finite(uv[3]) and Finite(uv[4])
                        and uv[1]>=0 and uv[2]<=1 and uv[3]>=0 and uv[4]<=1 and uv[2]>uv[1] and uv[4]>uv[3] then
                        result[#result+1]={id=tile.id,x=l,y=t,width=r-l,height=b-t,quad=q,u0=uv[1],u1=uv[2],v0=uv[3],v1=uv[4]}
                    end
                end
            end
        elseif type(tile)=="table" and Integer(tile.x,0,63) and Integer(tile.y,0,63)
            and Integer(tile.id,1,4294967295) then
            local left,top=(32-tile.x)*size,(32-tile.y)*size
            local l,r=math.min(west,left),math.max(east,left-size)
            local t,b=math.min(north,top),math.max(south,top-size)
            if l-r>1e-8 and t-b>1e-8 then
                result[#result+1]={id=tile.id,x=(west-l)/(west-east)*width,
                    y=(north-t)/(north-south)*height,width=(l-r)/(west-east)*width,
                    height=(t-b)/(north-south)*height,u0=(left-l)/size,u1=(left-r)/size,
                    v0=(top-t)/size,v1=(top-b)/size}
            end
        end
    end
    return result
end
local _,Maps=...
if Maps then Maps.TerrainGeometry=G end
return G
