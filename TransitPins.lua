local _, Maps = ...
local T=Maps.Transit

local function label(route)
    return route.kind=="tram" and Maps:T("TRANSIT_TRAM") or Maps:T(route.kind=="ship" and "TRANSIT_SHIP" or "TRANSIT_ZEPPELIN").." · "..route.name
end

function T:StopText(id,index,now)
    local route=self.routes[id]
    local info=C_Map.GetMapInfo(route.zones[index])
    local seconds,docked,clock=self:Wait(id,route.stops[index],now)
    if Maps.db.mapTrace and seconds then Maps:CheckClock(id,clock,"Countdown") end
    local event=seconds and Maps:T(docked and "TRANSIT_DEPART" or "TRANSIT_ARRIVE",
        math.floor(seconds/60),math.floor(seconds%60)) or Maps:T("TRANSIT_UNKNOWN")
    return (info and info.name or route.name).." · "..event
end

function T:TramText(station)
    if not self.routes then return end
    local now=self:Now()
    local best,docked,bestID,clock
    for id=1,2 do
        for index,stop in ipairs(self.routes[id].stops) do
            if self.routes[id].zones[index]==station then
                local wait,at,candidate=self:Wait(id,stop,now)
                if wait and (not best or (at and not docked) or (at==docked and wait<best)) then best,docked,bestID,clock=wait,at,id,candidate end
            end
        end
    end
    if Maps.db.mapTrace and best then Maps:CheckClock(bestID,clock,"Countdown") end
    if best then return Maps:T(docked and "TRAM_TIMER_DEPART" or "TRAM_TIMER_ARRIVE",math.ceil(best)) end
end

local function project(mapID,world,north,west)
    if not C_Map.GetMapPosFromWorldPos or not CreateVector2D then return end
    local continent=world==0 and 1415 or world==1 and 1414
    local target=mapID==947 and continent or mapID
    local actual,point=C_Map.GetMapPosFromWorldPos(world,CreateVector2D(north,west),target)
    if not point or actual~=target then return end
    local x,y=point:GetXY()
    if x<0 or x>1 or y<0 or y>1 then return end
    if target~=mapID then
        local l,r,t,b=C_Map.GetMapRectOnMap(target,mapID)
        if not b or r<=l or b<=t then return end
        x,y=l+x*(r-l),t+y*(b-t)
    end
    return x,y
end

-- Native projection can be unavailable even at a dock. Only use terrain
-- bounds for a served zone on the same continent as the current point.
local function routePosition(route,mapID,world,north,west,index)
    local x,y=project(mapID,world,north,west)
    if x then return x,y end
    for i,zone in ipairs(route.zones) do
        if zone==mapID and (not index or index==i) and route.points[route.stops[i][3]][2]==world then
            local region=Maps.terrainCatalog[PatchTools.isForever and "forever" or "era"].maps[mapID]
            local b=region and region.bounds
            if b and north<=b.north and north>=b.south and west<=b.west and west>=b.east then
                return (b.west-west)/(b.west-b.east),(b.north-north)/(b.north-b.south)
            end
            return
        end
    end
end

local function stopPosition(route,index,mapID)
    local pos=route.points[route.stops[index][3]]
    return routePosition(route,mapID,pos[2],pos[3],pos[4],index)
end

function T:Pin(key,id,index,parent)
    self.pins=self.pins or {}
    local pin=self.pins[key]
    if not pin then
        pin=CreateFrame("Button",nil,parent)
        self.pins[key]=pin
        local route=self.routes[id]
        pin.icon=pin:CreateTexture(nil,"ARTWORK")
        pin.icon:SetAllPoints()
        Maps:ApplyEntranceIcon(pin,index and route.kind.."Stop" or route.kind)
        local function showTooltip(button)
            GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
            local title=index and Maps:T(route.kind=="ship" and "TRANSIT_DOCK" or "TRANSIT_TOWER").." · "..route.name or label(route)
            GameTooltip:SetText(title)
            if not index then GameTooltip:AddLine(Maps:T("TRANSIT_ESTIMATE"),1,.85,.45,true) end
            for i=1,#route.stops do
                if not index or i==index then GameTooltip:AddLine(self:StopText(id,i,self:Now()),1,.85,.45,true) end
            end
            GameTooltip:Show()
        end
        if index then
            pin:RegisterForClicks("RightButtonUp")
            pin:SetScript("OnClick",function(_,button)
                if button~="RightButton" or not IsControlKeyDown() then return end
                local zone=route.zones[index]
                local x,y=stopPosition(route,index,zone)
                Maps:SetMarkerWaypoint(zone,x,y,label(route))
            end)
        end
        pin:SetScript("OnEnter",showTooltip)
        pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    elseif pin:GetParent()~=parent then pin:SetParent(parent) end
    return pin
end

function T:Draw()
    local map=Maps.map
    local visible=Maps.db.transportPins~=false and map and map:IsShown()
    local view=visible and Maps.placeView
    local special=view and view:IsShown()
    if not visible or (special and view.placeID~="tram") then
        if self.pins then for _,p in pairs(self.pins) do p:Hide() end end
        return
    end
    local mapID=map:GetMapID()
    local layers=mapID and not special and C_Map.GetMapArtLayers(mapID)
    local layer=layers and layers[Maps:GetReadyLayerIndex() or 1]
    local canvas=special and view.canvas or map:GetCanvas()
    local scale=special and view.canvas:GetScale() or map.ScrollContainer:GetCanvasScale()
    self.drawPass=(self.drawPass or 0)+1
    local stopLevel=special and canvas:GetFrameLevel()+80 or Maps:WorldMarkerLevel()
    local now=self:Now()
    local function draw(id,index,x,y,w,h,size,clock)
        if not x or x<0 or x>1 or y<0 or y>1 or not scale or scale<=0 then return end
        local p=self:Pin(id.."/"..(index or 0),id,index,canvas)
        p.pass=self.drawPass
        local px,py=x*w,-y*h
        local level=index and stopLevel or stopLevel+1
        Maps:SizeMarker(p,canvas,size,scale)
        if p:GetFrameLevel()~=level then p:SetFrameLevel(level) end
        if p.transitCanvas~=canvas or p.transitX~=px or p.transitY~=py then
            p.transitCanvas,p.transitX,p.transitY=canvas,px,py
            p:ClearAllPoints()
            p:SetPoint("CENTER",canvas,"TOPLEFT",px,py)
        end
        p:Show()
        if not index and Maps.db.mapTrace then
            Maps:CheckClock(id,clock,"Position")
        end
        if GameTooltip:IsOwned(p) then p:GetScript("OnEnter")(p) end
    end
    if self.dockMap~=mapID then
        self.dockMap=mapID
        self.dockLocations={}
    end
    for id,route in pairs(self.routes) do
        local phase,_,lane,clock=self:Phase(id,now)
        if route.kind=="tram" then
            if phase and Maps.db.tramTimerTest then
                local _,_,west=self:Position(id,phase)
                if west and special then
                    local b=view.data.bounds
                    draw(id,nil,(b.west-lane)/(b.west-b.east),(b.north+west)/(b.north-b.south),1002,668,27,clock)
                elseif west and layer and (mapID==947 or mapID==1415) then
                    local f=math.max(0,math.min(1,(west+11.4)/2482.28))
                    local x,y=project(mapID,0,-4839.8+f*(-8351.7+4839.8),-1321+f*(521.5+1321))
                    draw(id,nil,x,y,layer.layerWidth,layer.layerHeight,25,clock)
                end
            end
        elseif layer then
            for i=1,#route.stops do
                local key=id*10+i
                local loc=self.dockLocations[key]
                if not loc or (not loc.x and now>=loc.retry) then
                    local x,y=stopPosition(route,i,mapID)
                    loc={x=x,y=y,retry=now+3}
                    self.dockLocations[key]=loc
                end
                draw(id,i,loc.x,loc.y,layer.layerWidth,layer.layerHeight,21)
            end
            if phase then
                local world,n,w=self:Position(id,phase)
                if world then
                    local x,y=routePosition(route,mapID,world,n,w)
                    draw(id,nil,x,y,layer.layerWidth,layer.layerHeight,27,clock)
                end
            end
        end
    end
    if self.pins then for _,pin in pairs(self.pins) do if pin.pass~=self.drawPass then pin:Hide() end end end
end
