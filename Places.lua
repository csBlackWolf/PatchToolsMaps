local _, Maps = ...
local names={gnomerApproach="PLACE_GNOMER_ACCESS",oldIronforge="PLACE_OLD_IF",tram="PLACE_TRAM",
    [34]="PLACE_STOCKADES",[36]="PLACE_DEADMINES",[90]="PLACE_GNOMEREGAN",[43]="PLACE_WAILING",[249]="PLACE_ONYXIA",[389]="PLACE_RAGEFIRE",[3065]="PLACE_IF_DUNGEON",
    [309]="PLACE_ZULGURUB",
    [533]="PLACE_NAXXRAMAS",
    [509]="PLACE_THERUINSOFAHNQIRAJ",
    [531]="PLACE_THETEMPLEOFAHNQIRAJ",
    [409]="PLACE_MOLTENCORE",
    [469]="PLACE_BLACKWINGLAIR",
    [33]="PLACE_SHADOWFANGKEEP",
    [48]="PLACE_BLACKFATHOMDEEPSA",
    [47]="PLACE_RAZORFENKRAUL",
    [129]="PLACE_RAZORFENDOWNS",
    [70]="PLACE_ULDAMAN",
    [209]="PLACE_ZULFARRAK",
    [349]="PLACE_MARAUDON",
    [109]="PLACE_THESUNKENTEMPLE",
    [289]="PLACE_SCHOLOMANCE",
    [329]="PLACE_STRATHOLME",
}
local instanceIDs={34,36,43,90,249,389,3065,33,48,47,129,70,209,349,109,289,329,309,409,469,509,531,533}
local atlasKeys={
    [309]="CL_ZulGurub",
    [533]="CL_Naxxramas",
    [509]="CL_TheRuinsofAhnQiraj",
    [531]="CL_TheTempleofAhnQiraj",
    [409]="CL_MoltenCore",
    [469]="CL_BlackwingLair",
    [33]="CL_ShadowfangKeep",
    [48]="CL_BlackfathomDeepsA",
    [47]="CL_RazorfenKraul",
    [129]="CL_RazorfenDowns",
    [70]="CL_Uldaman",
    [209]="CL_ZulFarrak",
    [349]="CL_Maraudon",
    [109]="CL_TheSunkenTemple",
    [289]="CL_Scholomance",
    [329]="CL_Stratholme",

    [34]="CL_TheStockade",[36]="CL_TheDeadmines",[43]="CL_WailingCaverns",
    [90]="CL_Gnomeregan",[249]="CL_OnyxiasLair",[389]="CL_RagefireChasm",
    [3065]="CF_HallofThanes",
}

-- The Atlas map registry is populated by the enabled module. AtlasLoot's
-- file references alone do not imply that any images are installed.
local function AtlasImage(key)
    local metadata=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if metadata and tonumber(metadata("Atlas","X-Curse-Project-ID"))==1115649 then
        return "Interface\\AddOns\\Atlas\\Images\\Atlas_ClassicWoW\\"..key
    end
    return "Interface\\AddOns\\Atlas_ClassicWoW\\Images\\"..key
end

local function AtlasKey(id)
    if type(AtlasMaps)~="table" or (id==3065 and not PatchTools.isForever) then return end
    local key=atlasKeys[id]
    if type(id)=="string" and id:match("^C[FL]_%w+$") and not id:match("Ent$") then key=id end
    if key and PatchTools.isForever then
        local variant=key:gsub("^CL_","CF_")
        if id==349 then variant="CF_MaraudonA" end
        if AtlasMaps[variant] or id==389 or key=="CL_RagefireChasm" then key=variant end
    elseif key and key:match("^CF_") then return end
    local entry=key and AtlasMaps[key]
    if type(entry)=="table" and entry.Module=="Atlas_ClassicWoW" then return key end
end

local function InstanceTooltip(id)
    local text=Maps:T(names[id])
    if not AtlasKey(id) then text=text.."\n|cffaaaaaa"..Maps:T("PLACE_ATLAS_MISSING").."|r" end
    return text
end

Maps.AtlasKey=AtlasKey

-- World positions of the two instanceportal.m2 models in WMO 109593.
local gnomerPortals={
    {name="PLACE_GNOMER_MAIN",north=-5162.7167,west=930.7570},
    {name="PLACE_GNOMER_WORKSHOP",north=-4858.4037,west=776.0722},
}
-- User-measured portal positions, separately in Azeroth and tram world space.
local tramStops={
    {mapID=1453,name="PLACE_STORMWIND",north=-8351.7001953125,west=521.5,tramNorth=70.099998474121,tramWest=2491},
    {mapID=1455,name="PLACE_IRONFORGE",north=-4839.8002929688,west=-1321,tramNorth=71.099998474121,tramWest=10.60000038147},
}
local function ProjectWorld(bounds,north,west)
    return (bounds.west-west)/(bounds.west-bounds.east),(bounds.north-north)/(bounds.north-bounds.south)
end
local function ClampPan(pan,first,last,center,size,scale)
    local low,high=(first-center)*scale,(last-center)*scale
    local value
    if high-low<=size then value=-(low+high)/2
    else value=math.max(size/2-high,math.min(-size/2-low,pan)) end
    return math.abs(value)<.00001 and 0 or value
end

function Maps:GetPlaces()
    local product=PatchTools and (PatchTools.isForever and "forever" or PatchTools.isClassicEra and "era")
    return product and self.placeCatalog and self.placeCatalog[product]
end

function Maps:ClosePlace()
    if self.atlasBrowser then self.atlasBrowser:Hide() end
    if self.placeView then self.placeView:Hide(); self.placeView.drag=nil end
    self.autoPlaceID=nil
    self.tramDestination=nil
end

function Maps:LayoutPlaceView()
    local view=self.placeView
    if not view or not view:IsShown() then return end
    local width,height=view.viewport:GetWidth(),view.viewport:GetHeight()
    if width<=0 or height<=0 then return end
    local scale=math.min(width/1002,height/668)*view.zoom
    -- Bound the actual imagery, not the aspect-ratio padding around the tram.
    -- When an axis fits, it is centered and cannot be dragged out of view.
    local bounds=view.contentBounds
    view.panX=ClampPan(view.panX,bounds.left,bounds.right,501,width,scale)
    view.panY=ClampPan(view.panY,bounds.top,bounds.bottom,334,height,scale)
    local key=width..":"..height..":"..view.zoom..":"..view.panX..":"..view.panY
    if view.layoutKey~=key then
        view.canvas:SetScale(scale)
        self:SyncMarkerScale(view.canvas,scale)
        view.canvas:ClearAllPoints()
        view.canvas:SetPoint("CENTER",view.viewport,"CENTER",view.panX/scale,view.panY/scale)
        view.layoutKey=key
    end
    view.tramTimerBar:SetShown(view.placeID=="tram" and not not self.db.tramTimerTest)
    if view.placeID=="tram" then view.tramTimerText:SetText(self:GetTramTimerText()) end
    view.player:Hide()
    for i,stop in ipairs(tramStops) do
        local button=view.tramExits[i]
        button:SetShown(view.placeID=="tram")
        if view.placeID=="tram" then
            local x,y=ProjectWorld(view.data.bounds,-stop.tramWest,stop.tramNorth)
            button:ClearAllPoints(); button:SetPoint("CENTER",view.canvas,"TOPLEFT",x*1002,-y*668)
            self:SizeEntranceIcon(button,scale)
        end
    end
    for i,portal in ipairs(gnomerPortals) do
        local pin=view.gnomerPortals[i]
        pin:SetShown(view.placeID=="gnomerApproach")
        if view.placeID=="gnomerApproach" and view.layoutKey~=pin.layoutKey then
            local x,y=ProjectWorld(view.data.bounds,portal.north,portal.west)
            pin:ClearAllPoints()
            pin:SetPoint("CENTER",view.canvas,"TOPLEFT",x*1002,-y*668)
            self:SizeEntranceIcon(pin,scale)
            pin.layoutKey=view.layoutKey
        end
    end
    view.dungeonEntrance:Hide()
    if view.placeID=="oldIronforge" and PatchTools.isForever then
        -- Door position reported by the user inside the lower room.
        local b=view.data.bounds
        local x=(b.west-(-931.5))/(b.west-b.east)
        local y=(b.north-(-4822.8002929688))/(b.north-b.south)
        view.dungeonEntrance:ClearAllPoints()
        view.dungeonEntrance:SetPoint("CENTER",view.canvas,"TOPLEFT",x*1002,-y*668)
        self:SizeEntranceIcon(view.dungeonEntrance,scale)
        view.dungeonEntrance:Show()
    end
    -- No floor is inferred from XY or a repeated subzone name. Only show the
    -- player's XY on the manually selected view when its world map matches.
    if view.data.worldMapID and type(UnitPosition)=="function" then
        local ok,north,west,_,worldID=pcall(UnitPosition,"player")
        local b=view.data.bounds
        if ok and worldID==view.data.worldMapID and type(north)=="number" and type(west)=="number" then
            -- Global WMO at origin: raw world XY = -model XY. The tram
            -- image uses (model Y,-model X), a quarter turn from world north.
            local quarterTurn=view.placeID=="tram" or view.data.quarterTurn
            if quarterTurn then north,west=-west,north end
            local x,y=(b.west-west)/(b.west-b.east),(b.north-north)/(b.north-b.south)
            if x>=0 and x<=1 and y>=0 and y<=1 then
                view.player:ClearAllPoints(); view.player:SetPoint("CENTER",view.canvas,"TOPLEFT",x*1002,-y*668)
                view.player:SetSize(32/scale,32/scale)
                if type(GetPlayerFacing)=="function" then
                    local facing=GetPlayerFacing()
                    if type(facing)=="number" then view.player:SetRotation(facing+(quarterTurn and math.pi/2 or 0)) end
                end
                view.player:Show()
            end
        end
    end
end

local function ProjectRect(from,to,x,y)
    if type(C_Map.GetMapRectOnMap)~="function" then return end
    local ok,minX,maxX,minY,maxY=pcall(C_Map.GetMapRectOnMap,from,to)
    if not ok or type(minX)~="number" or type(maxX)~="number" or type(minY)~="number" or type(maxY)~="number" then return end
    if maxX<=minX or maxY<=minY then return end
    x,y=minX+(maxX-minX)*x,minY+(maxY-minY)*y
    if x>=0 and x<=1 and y>=0 and y<=1 then return x,y end
end

-- UiMapAssignment for 1414/1415 is identical in Era and Forever.
-- Some clients return an empty zone rectangle on the continent map.
local continentBounds={
    [1414]={north=12799.9,south=-11733.3,west=17066.6,east=-19733.21},
    [1415]={north=7466.6,south=-16000,west=16000,east=-19199.9},
}
local function ProjectOverview(zone,continent,target,x,y,source)
    local px,py=ProjectRect(zone,target,x,y)
    if px then return px,py end
    if target==947 then px,py=ProjectRect(zone,continent,x,y) end
    if not px and source then
        local b=source.bounds
        px,py=ProjectWorld(continentBounds[continent],b.north-y*(b.north-b.south),b.west-x*(b.west-b.east))
    end
    if target==continent then return px,py end
    if px then return ProjectRect(continent,target,px,py) end
end

function Maps:GetPlaceAnchorPosition(mapID)
    if mapID==1455 then return .440,.519 end
    if mapID~=1426 and mapID~=1415 and mapID~=947 then return end
    if mapID~=1426 then
        local regions=self.terrainCatalog[PatchTools.isForever and "forever" or "era"].maps
        return ProjectOverview(1455,1415,mapID,.440,.519,regions[1455])
    end
    local x,y=ProjectRect(1455,mapID,.440,.519)
    if x then return x,y end
    -- Ironforge and Dun Morogh may be siblings without a native rectangle.
    local regions=self.terrainCatalog[PatchTools.isForever and "forever" or "era"].maps
    local city,zone=regions[1455].bounds,regions[1426].bounds
    local north=city.north-(city.north-city.south)*.519
    local west=city.west-(city.west-city.east)*.440
    return ProjectWorld(zone,north,west)
end

function Maps:ZoomPlace(delta)
    local view=self.placeView
    if not view or not view:IsShown() or delta==0 then return end
    view.drag=nil
    local previous=view.zoom
    view.zoom=math.max(1,math.min(view.maxZoom,previous*(delta>0 and 1.25 or .8)))
    local ratio=view.zoom/previous
    local centerX,centerY=view.viewport:GetCenter()
    local focusX,focusY=0,0
    if type(centerX)=="number" and type(centerY)=="number" then
        local x,y=GetCursorPosition(); local effective=view:GetEffectiveScale()
        focusX,focusY=x/effective-centerX,y/effective-centerY
    end
    view.panX=focusX-(focusX-view.panX)*ratio
    view.panY=focusY-(focusY-view.panY)*ratio
    self:LayoutPlaceView()
end

local function OpenPlace(self,id)
    local places=self:GetPlaces()
    local key=AtlasKey(id)
    local data=key and {atlasKey=key} or (id=="tram" and places and places.tram)
    local view=self.placeView
    if not data or not view or not self:UseCustomFrame() then return false end
    self.autoPlaceID=nil
    view.data,view.placeID=data,id
    view.zoom,view.panX,view.panY=1,0,0
    view.maxZoom=id=="tram" and 16 or 4
    if self.atlasBrowser then self.atlasBrowser:Hide() end
    view.title:SetText(key and self:AtlasTitle(key,names[id]) or self:T(names[id] or id))
    -- Square Atlas diagrams have no world transform. Never project the player.
    local plan
    if key then
        plan={{id=AtlasImage(key),
            x=167,y=0,width=668,height=668,u0=0,u1=1,v0=0,v1=1}}
    else
        plan=self.TerrainGeometry.Plan(data.tiles,data.bounds,1002,668)
    end
    local bounds={left=math.huge,right=-math.huge,top=math.huge,bottom=-math.huge}
    for i,row in ipairs(plan) do
        bounds.left=math.min(bounds.left,row.x); bounds.right=math.max(bounds.right,row.x+row.width)
        bounds.top=math.min(bounds.top,row.y); bounds.bottom=math.max(bounds.bottom,row.y+row.height)
        local texture=view.textures[i]
        if not texture then texture=view.canvas:CreateTexture(nil,"ARTWORK"); view.textures[i]=texture end
        if self:ApplyMapImageTile(texture,row)==false then self:ClosePlace(); return false end
    end
    if #plan==0 then self:ClosePlace(); return false end
    self:FillAtlasPanel(view,key)
    view.contentBounds=bounds
    for i=#plan+1,#view.textures do view.textures[i]:Hide() end
    view:Show(); self:LayoutPlaceView(); self:UpdatePlaceAnchor()
    return true
end

function Maps:OpenPlace(id)
    local opened=OpenPlace(self,id)
    if self.db.mapTrace then
        self:CheckMap(id=="tram" and "TramView" or "Atlas",opened and self.placeView:IsShown() and self.placeView.placeID==id)
    end
    return opened
end

-- Surface access points. Stormwind has different city-map bounds in Era
-- and Forever, so use the same physical canal doorway in both products.
local dungeonDoors={
    {id=34,zone=1453,surrounding=1429,continent=1415,north=-8784,west=835},
    {id=36,zone=1436,continent=1415,x=.426,y=.718,name="PLACE_DEADMINES"},
    {id=90,zone=1426,continent=1415,x=.24,y=.40,name="PLACE_GNOMEREGAN"},
    {id=43,zone=1413,continent=1414,x=.460,y=.363},
    {id=389,zone=1454,surrounding=1411,continent=1414,x=.528,y=.496},
    {id=249,zone=1445,continent=1414,x=.52,y=.76,raid=true},
    {id=309,zone=1434,continent=1415,north=-11916.06,west=-1224.58,raid=true},
    {id=533,zone=1423,continent=1415,north=3133.15,west=-3730.29,raid=true},
    -- The two raids share the same approach on the surface.
    {id=509,zone=1451,continent=1414,north=-8114.46,west=1526.37,raid=true,choices={509,531}},
    {id=409,zone=1428,surrounding=1427,continent=1415,north=-7510.87,west=-1035.87,raid=true,choices={409,469}},
    {id=33,zone=1421,continent=1415,north=-231,west=1572},
    {id=48,zone=1440,continent=1414,x=.145,y=.142},
    {id=47,zone=1413,continent=1414,x=.429,y=.902},
    {id=129,zone=1413,continent=1414,x=.49,y=.939},
    {id=70,zone=1418,continent=1415,x=.446,y=.121},
    {id=209,zone=1446,continent=1414,x=.387,y=.2},
    {id=349,zone=1443,continent=1414,x=.296,y=.625},
    {id=109,zone=1435,continent=1415,x=.699,y=.536},
    {id=289,zone=1422,continent=1415,north=1274.78,west=-2552.56},
    {id=329,zone=1423,continent=1415,north=3392.32,west=-3378.48},
}

local function DoorPosition(door,mapID,regions)
    local x,y=door.x,door.y
    local source=regions[door.zone]
    if not x then
        if not source then return end
        x,y=ProjectWorld(source.bounds,door.north,door.west)
    end
    if mapID==door.zone then return x,y end
    if mapID==door.surrounding then
        local dest=regions[mapID]
        if source and dest then
            local b=source.bounds
            return ProjectWorld(dest.bounds,b.north-y*(b.north-b.south),b.west-x*(b.west-b.east))
        end
    elseif mapID==door.continent or mapID==947 then
        return ProjectOverview(door.zone,door.continent,mapID,x,y,source)
    end
end

-- Paired trailheads in tenths of a map percent. Coordinates cross-checked
-- against the local D4Lib zone crossing data. No runtime addon dependency.
local function BuildCrossings(forever)
    local zones={}
    local function add(from,to,x,y,note)
        local list=zones[from] or {}
        zones[from]=list
        list[#list+1]={from=from,to=to,x=x/1000,y=y/1000,note=note}
    end
    local function pair(a,b,x,y,u,v,note)
        add(a,b,x,y,note)
        add(b,a,u,v,note)
    end
    -- Eastern Kingdoms
    pair(1429,1436,211,797,621,180)
    pair(1429,1433,933,724,34,forever and 712 or 732)
    pair(1429,1453,326,498,forever and 744 or 624,forever and 924 or 724)
    pair(1431,1436,80,639,680,629)
    pair(1431,1434,447,880,393,66)
    pair(1431,1433,943,104,forever and 46 or 86,forever and 852 or 882)
    pair(1431,1430,885,410,321,354)
    pair(1430,1435,589,423,38,612)
    pair(1435,1419,335,749,523,108)
    pair(1433,1428,forever and 416 or 474,forever and 99 or 144,784,779)
    pair(1427,1428,337,791,297,405,"BLACKROCK")
    pair(1427,1418,689,540,54,612)
    pair(1427,1432,786,175,185,831,"KEY")
    pair(1432,1418,469,770,512,149)
    pair(1426,1455,534,352,220,776)
    pair(1426,1432,844,312,205,175,"NORTH")
    pair(1426,1432,823,536,216,663,"SOUTH")
    pair(1432,1437,255,110,561,704,"ALGAZ")
    -- The drop near Brewnall is not a return route.
    add(1426,1437,306,346,"DROP")
    pair(1437,1417,514,104,455,890)
    pair(1417,1424,210,307,811,562)
    pair(1424,1421,138,463,664,799)
    pair(1424,1416,549,114,519,689)
    pair(1424,1425,847,319,65,616)
    pair(1425,1422,242,305,654,865)
    pair(1416,1422,808,343,442,872)
    pair(1422,1423,698,504,forever and 91 or 119,forever and 618 or 728)
    pair(1420,1422,835,707,287,576)
    pair(1420,1421,550,728,678,51)
    pair(1420,1458,620,651,663,53)
    -- Kalimdor
    pair(1411,1454,456,124,525,838)
    pair(1411,1413,352,425,627,193)
    add(1454,1413,182,607)
    pair(1412,1413,forever and 671 or 691,forever and 626 or 606,413,587)
    pair(1412,1456,forever and 376 or 378,forever and 390 or 330,358,629)
    pair(1412,1456,forever and 400 or 406,forever and 312 or 202,514,314)
    pair(1413,1445,499,785,301,472)
    pair(1413,1441,442,916,323,240,"LIFT")
    pair(1413,1442,364,276,803,925)
    pair(1413,1440,489,72,687,869)
    pair(1438,1457,560,898,304,415)
    pair(1438,1457,363,545,870,359)
    pair(1439,1440,434,941,292,149)
    pair(1439,1440,376,949,207,162)
    pair(1439,1440,278,930,96,108)
    pair(1440,1442,424,712,783,429,"TUNNEL")
    pair(1440,1448,559,303,546,893)
    pair(1440,1447,943,474,107,754)
    pair(1448,1452,651,84,280,346,"TIMBER")
    add(1450,1448,358,725,"TIMBER")
    pair(1442,1443,305,755,535,60)
    pair(1443,1444,417,945,450,78)
    pair(1444,1441,888,412,84,120)
    pair(1441,1446,750,934,507,225)
    pair(1446,1449,272,578,706,787)
    pair(1449,1451,295,224,817,161)
    if forever then
        pair(1433,2548,440,110,160,690)
        pair(1435,2548,675,85,253,710)
        add(2548,1418,320,300)
        add(1412,1443,280,227)
        add(1412,1442,440,130)
    end
    return zones
end

local function CrossingButton(self,canvas)
    local pin=CreateFrame("Button",nil,canvas)
    pin:Hide()
    pin.icon=pin:CreateTexture(nil,"ARTWORK")
    pin.icon:SetAllPoints(pin)
    pin.icon:SetTexture("Interface\\AddOns\\PatchToolsMaps\\Media\\Signpost")
    pin:RegisterForClicks("LeftButtonUp","RightButtonDown")
    pin.ptmPress=false
    if pin.SetPropagateMouseClicks then pin:SetPropagateMouseClicks(false) end
    pin:SetScript("OnMouseDown",function(button,key)
        button.ptmPress={key=key,ctrl=IsControlKeyDown(),route=button.route}
    end)
    pin:SetScript("OnHide",function(button) button.ptmPress=false end)
    pin:SetScript("OnEnter",function(button)
        local route=button.route
        GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
        GameTooltip:SetText(button.destination,1,1,1,1,true)
        GameTooltip:AddLine(self:T("CROSSING"),.75,.75,.75)
        if route.note then
            local danger=route.note=="DROP"
            GameTooltip:AddLine(self:T("CROSS_"..route.note),1,danger and .3 or .82,danger and .22 or .35,true)
        end
        GameTooltip:AddLine(self:T("CROSS_ACTIONS"),.93,.9,.75,true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    pin:SetScript("OnClick",function(button,click)
        local route,press=button.route,button.ptmPress
        button.ptmPress=false
        if not route or self.map:GetMapID()~=route.from or (press and press.route~=route) then return end
        if press then click=press.key end
        local ctrl=(press and press.ctrl) or IsControlKeyDown()
        self.lastCrossingInput=(ctrl and "Ctrl+" or "")..tostring(click)
        if ctrl then
            if click~="RightButton" then return end
            local title=button.destination
            if route.note=="DROP" then title=self:T("CROSS_DANGER").." - "..title end
            local placed=self:SetMarkerWaypoint(route.from,route.x,route.y,title)
            self.lastCrossingInput=self.lastCrossingInput..(placed and " waypoint" or " unavailable")
            if not placed then
                PatchTools:Print(self:T("CROSS_NO_PIN"))
            end
        elseif click=="LeftButton" then
            if InCombatLockdown() then PatchTools:Print(self:T("CROSS_COMBAT")); return end
            GameTooltip:Hide()
            self.zoneFollowPending=nil
            self.map:SetMapID(route.to)
        end
    end)
    return pin
end

function Maps:UpdateCrossings(mapID,layer,level,scale)
    local rows=layer and self.db.zoneCrossings and self.crossings[mapID]
    local canvas=self.map:GetCanvas()
    for i,pin in ipairs(self.crossingPins) do
        local route=rows and rows[i]
        if not route or layer.layerWidth<=0 or layer.layerHeight<=0 then
            if pin:IsShown() then pin:Hide() end
            pin.route=nil
        else
            if pin:GetFrameLevel()~=level then pin:SetFrameLevel(level) end
            if route~=pin.route or not pin:IsShown() or pin.w~=layer.layerWidth or pin.h~=layer.layerHeight then
                local info=C_Map.GetMapInfo and C_Map.GetMapInfo(route.to)
                if info and info.name then
                    pin.route,pin.destination=route,info.name
                    pin.w,pin.h=layer.layerWidth,layer.layerHeight
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER",canvas,"TOPLEFT",route.x*pin.w,-route.y*pin.h)
                    if route.note=="DROP" then pin.icon:SetVertexColor(1,.24,.15)
                    else pin.icon:SetVertexColor(1,.79,.32) end
                    self:SizeMarker(pin,canvas,18,scale)
                    pin:Show()
                else pin:Hide(); pin.route=nil end
            end
        end
    end
end

function Maps:UpdateDungeonEntrances(level,scale)
    if not self.dungeonPins then return end
    local mapID=self.map:GetMapID()
    local visible=self.map:IsShown() and self:UseCustomFrame() and not self.placeView:IsShown()
    local layers=visible and C_Map.GetMapArtLayers(mapID)
    local layer=layers and layers[self:GetReadyLayerIndex() or 1]
    self:UpdateCrossings(mapID,layer,level,scale)
    if self.rareOverlay then self.rareOverlay:Draw(self,mapID,layer,level,scale) end
    local regions=self.terrainCatalog[PatchTools.isForever and "forever" or "era"].maps
    for _,door in ipairs(dungeonDoors) do
        local pin=self.dungeonPins[door.id]
        if pin:GetFrameLevel()~=level then pin:SetFrameLevel(level) end
        local overview=mapID==door.continent or mapID==947
        if not layer or not (overview or mapID==door.zone or mapID==door.surrounding) then
            pin:Hide()
        elseif not pin:IsShown() or pin.lastMap~=mapID
            or pin.lastWidth~=layer.layerWidth or pin.lastHeight~=layer.layerHeight then
            local x,y=DoorPosition(door,mapID,regions)
            local valid=x and y and x>=0 and x<=1 and y>=0 and y<=1
            if self.db.mapTrace and (valid or pin.failedProjection~=mapID) then
                self:CheckMap("PortalPosition",not not valid)
            end
            pin.failedProjection=not valid and mapID or nil
            if valid then
                local kind=door.raid and "raid" or "dungeon"
                if pin.entranceKind~=kind then self:ApplyEntranceIcon(pin,kind) end
                pin:ClearAllPoints()
                pin:SetPoint("CENTER",self.map:GetCanvas(),"TOPLEFT",x*layer.layerWidth,-y*layer.layerHeight)
                self:SizeEntranceIcon(pin,scale,overview,self.map:GetCanvas())
                pin.lastMap,pin.lastWidth,pin.lastHeight=mapID,layer.layerWidth,layer.layerHeight
                pin:Show()
            else pin:Hide() end
        end
    end
end

function Maps:UpdatePlaceAnchor()
    local scale=self.map.ScrollContainer:GetCanvasScale()
    if type(scale)~="number" or scale<=0 then
        self.markerScale=nil
        for pin in pairs(self.markerPixels or {}) do
            if pin.ptmCanvas==self.map:GetCanvas() then pin:Hide() end
        end
        return
    end
    local level=self:WorldMarkerLevel()
    self:SyncMarkerScale(self.map:GetCanvas(),scale)
    self:UpdateDungeonEntrances(level,scale)
    self:UpdateTramEntrances(level,scale)
    local anchor=self.placeAnchor
    if not anchor then return end
    local mapID=self.map:GetMapID()
    local overview=mapID==1415 or mapID==947
    local x,y=self:GetPlaceAnchorPosition(mapID)
    local wanted=not not (x and PatchTools.isForever and self.map:IsShown() and self:UseCustomFrame()
        and not self.placeView:IsShown())
    if not wanted then anchor:Hide(); return end
    local layers=C_Map.GetMapArtLayers(mapID)
    local layer=layers and layers[self:GetReadyLayerIndex() or 1]
    if not layer then anchor:Hide(); return end
    anchor:ClearAllPoints()
    -- Entrance supplied by the user at the High Seat, not a guessed dungeon POI.
    anchor:SetPoint("CENTER",self.map:GetCanvas(),"TOPLEFT",layer.layerWidth*x,-layer.layerHeight*y)
    self:SizeEntranceIcon(anchor,scale,overview,self.map:GetCanvas())
    if anchor:GetFrameLevel()~=level then anchor:SetFrameLevel(level) end
    anchor:Show()
end

function Maps:GetTramEntrancePosition(index,mapID)
    local stop=tramStops[index]
    if not stop then return end
    local zone=stop.mapID==1453 and 1429 or 1426
    local product=PatchTools.isForever and "forever" or "era"
    local regions=self.terrainCatalog[product].maps
    if mapID==stop.mapID or mapID==zone then
        local region=regions[mapID]
        if region then return ProjectWorld(region.bounds,stop.north,stop.west) end
        return
    end
    if mapID~=1415 and mapID~=947 then return end
    local city=regions[stop.mapID]
    if not city then return end
    local x,y=ProjectWorld(city.bounds,stop.north,stop.west)
    local projectedX,projectedY=ProjectRect(stop.mapID,mapID,x,y)
    if projectedX then return projectedX,projectedY end
    if mapID==947 then
        projectedX,projectedY=ProjectRect(stop.mapID,1415,x,y)
        if projectedX then return ProjectRect(1415,947,projectedX,projectedY) end
    end
end

function Maps:UpdateTramEntrances(level,scale)
    if not self.tramEntrances then return end
    local mapID=self.map:GetMapID()
    local visible=self.map:IsShown() and self:UseCustomFrame() and not self.placeView:IsShown()
    local layers=visible and C_Map.GetMapArtLayers(mapID)
    local layer=layers and layers[self:GetReadyLayerIndex() or 1]
    for i,stop in ipairs(tramStops) do
        local button=self.tramEntrances[i]
        local x,y=self:GetTramEntrancePosition(i,mapID)
        local wanted=visible and x and layer
        if wanted then
            button:ClearAllPoints()
            button:SetPoint("CENTER",self.map:GetCanvas(),"TOPLEFT",layer.layerWidth*x,-layer.layerHeight*y)
            self:SizeEntranceIcon(button,scale,mapID==1415 or mapID==947,self.map:GetCanvas())
            if button:GetFrameLevel()~=level then button:SetFrameLevel(level) end
            button:Show()
        else button:Hide() end
    end
end

function Maps:GoToTramCity(mapID)
    if mapID~=1453 and mapID~=1455 then return end
    -- Native map changes are deferred just like automatic zone following.
    if InCombatLockdown and InCombatLockdown() then self.tramDestination=mapID; return end
    self:ClosePlace()
    self.zoneFollowPending=nil
    self.map:SetMapID(mapID)
end

function Maps:FlushTramDestination()
    local destination=self.tramDestination
    if destination and self.map:IsShown() and self.placeView:IsShown() and self.placeView.placeID=="tram" then
        self:GoToTramCity(destination)
    else self.tramDestination=nil end
end

-- Check the player's native map separately from the map being browsed.
local function hidden(v)
    return issecretvalue and issecretvalue(v)
end
local function playerMapProbe(label,xyLabel,lookup,...)
    local prefix=label.."="
    if type(lookup)~="function" then return prefix.."unsupported" end
    local ok,id=pcall(lookup,...)
    if not ok then return prefix.."error" end
    if hidden(id) then return prefix.."restricted" end
    if type(id)~="number" or not (id>0 and id<math.huge) then return prefix.."unavailable" end
    local result=prefix..id.."; "..xyLabel.."="
    if not C_Map or not C_Map.GetPlayerMapPosition then return result.."unsupported" end
    local success,pos=pcall(C_Map.GetPlayerMapPosition,id,"player")
    if not success then return result.."error" end
    if hidden(pos) then return result.."restricted" end
    if not pos then return result.."unavailable" end
    local valid,x,y=pcall(pos.GetXY,pos)
    if not valid then return result.."error" end
    if hidden(x) or hidden(y) then return result.."restricted" end
    if type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1 and (x~=0 or y~=0) then
        return result..("%.5f,%.5f"):format(x,y)
    end
    return result.."unavailable"
end

function Maps:BuildPlaceStatus()
    local text="Places: view="..tostring(self.placeView and self.placeView:IsShown() and self.placeView.placeID or "none")
    if self.lastCrossingInput then text=text.."; crossing="..self.lastCrossingInput end
    local view=self.placeView
    if view and view:IsShown() then
        text=text.."; zoom="..tostring(view.zoom).."; pan="..tostring(view.panX)..","..tostring(view.panY)
            .."; viewport="..tostring(view.viewport:GetWidth()).."x"..tostring(view.viewport:GetHeight())
    end
    if type(UnitPosition)=="function" then
        local ok,north,west,z,worldID=pcall(UnitPosition,"player")
        if ok and not hidden(worldID) then
            if hidden(north) or hidden(west) or hidden(z) then
                text=text.."; position=restricted"
            else
                text=text.."; position="..tostring(north)..","..tostring(west)..","..tostring(z)
            end
            text=text.."; world="..tostring(worldID)
            if type(worldID)~="number" or not atlasKeys[worldID] then return text end
        else
            text=text.."; position=unavailable"
        end
    else
        text=text.."; position=unavailable"
    end
    -- A minimap ID can exist even when the world map lookup returned nil.
    -- Neither the instance ID nor the browsed map identifies the player's floor.
    return text.."; "..playerMapProbe("uiMap","playerXY",C_Map and C_Map.GetBestMapForUnit,"player")
        .."; "..playerMapProbe("miniMap","miniXY",C_Minimap and C_Minimap.GetUiMapID)
end

-- Unlike C_Map percentages, UnitPosition remains available in the tram.
function Maps:GetPlayerPlaceID()
    local worldID
    if type(UnitPosition)=="function" then
        local ok,_,_,_,world=pcall(UnitPosition,"player")
        if ok then worldID=world end
    end
    if worldID==nil and type(GetInstanceInfo)=="function" then
        worldID=select(8,GetInstanceInfo())
    end
    if worldID==369 then return "tram" end
    if AtlasKey(worldID) then return worldID end
end

function Maps:FollowPlayerPlace(opening)
    local current=self:GetPlayerPlaceID()
    local previous=self.playerPlaceID
    self.playerPlaceID=current
    if self.autoPlaceID and current~=self.autoPlaceID then self:ClosePlace() end
    if not self.db.followPlayerZone or not self.map:IsShown() or not current then return end
    if not opening and (current==previous or (self.placeView and self.placeView:IsShown())
        or (self.playerMapID and self.map:GetMapID()~=self.playerMapID)) then return end
    if self:OpenPlace(current) then
        self.autoPlaceID=current
        self.zoneFollowPending=nil
    end
end

function Maps:InstallQuickMenu()
    if self.placesDropdown then return end
    local dropdown=CreateFrame("Frame","PatchToolsMapsPlacesDropdown",self.map,"UIDropDownMenuTemplate")
    self.placesDropdown=dropdown
    local function populate(_,level)
        local places=self:GetPlaces() or {}
        local instances=level==2 and UIDROPDOWNMENU_MENU_VALUE=="instances"
        if level and level>1 and not instances then return end
        if not instances then
            local function Entry(label,callback,checked,disabled)
                local info=UIDropDownMenu_CreateInfo()
                info.text,info.func=self:T(label),callback
                info.notCheckable,info.checked,info.disabled=checked==nil,checked,disabled
                UIDropDownMenu_AddButton(info,level)
            end
            local function Toggle(key,label,disabled)
                Entry(label,function()
                    self.db[key]=not self.db[key]
                    if key=="tomtomCanvas" then self:UpdateWaypointClick() end
                    if key=="followPlayer" then self.followPaused=nil; self.followLastX=nil end
                    if key=="followPlayerZone" then self.zoneFollowPending=nil end
                    self:UpdateOptions()
                end,self.db[key],disabled)
            end
            local nativeOnly=PatchTools.isForever and not self.pinInputGuard
            Toggle("rememberZoom","REMEMBER_ZOOM",nativeOnly)
            Toggle("centerOnZoom","CENTER_ZOOM",nativeOnly)
            Toggle("followPlayer","FOLLOW_VIEW",nativeOnly)
            Toggle("followPlayerZone","FOLLOW_ZONE")
            Toggle("zoneCrossings","CROSSINGS")
            Toggle("tomtomCanvas","TOMTOM_CANVAS")
            Entry("QUICK_TERRAIN",function() self:ToggleTerrainPrototype() end,self.db.terrainPrototype==true,not self:TerrainAvailable())
            Entry("QUICK_OPTIONS",function() PatchTools:OpenOptions(); PatchTools:SelectOptionsPage("maps") end)
        end
        if instances then
            local browse=UIDropDownMenu_CreateInfo()
            browse.text=self:T("ATLAS_BROWSE"); browse.notCheckable=true
            browse.func=function() self:OpenAtlasBrowser() end
            UIDropDownMenu_AddButton(browse,level)
        end
        local choices=instances and instanceIDs or {"tram"}
        for _,id in ipairs(choices) do
            if (id=="tram" and places.tram) or AtlasKey(id) then
                local info=UIDropDownMenu_CreateInfo()
                info.text,info.value=self:T(names[id]),id
                info.func=function() self:OpenPlace(id) end
                UIDropDownMenu_AddButton(info,level)
            end
        end
        if not instances and self:HasAtlasMaps() then
            local info=UIDropDownMenu_CreateInfo()
            info.text,info.value=self:T("PLACE_INSTANCES"),"instances"
            info.hasArrow,info.notCheckable=true,true
            UIDropDownMenu_AddButton(info,level)
        end
        if not instances then
            local report=UIDropDownMenu_CreateInfo()
            report.text,report.notCheckable=self:T("TRACE_EXPORT"),true
            report.func=function() self:OpenMapTrace() end
            UIDropDownMenu_AddButton(report,level)
        end
    end
    -- Avoid touching shared Blizzard dropdown state during addon loading.
    self:RegisterMapAction("PatchToolsMaps.quick",{
        icon="Interface\\Icons\\INV_Misc_Map_01",tooltip=function() return self:T("QUICK_MENU") end,
        onClick=function(button)
            if not self.quickInitialized then
                UIDropDownMenu_Initialize(dropdown,populate)
                self.quickInitialized=true
            end
            ToggleDropDownMenu(1,nil,dropdown,button,0,0)
        end,
    })
end

function Maps:InstallPlaces()
    self:InstallQuickMenu()
    if self.placeView or not self:GetPlaces() then return end
    local view=CreateFrame("Frame",nil,self.map.ScrollContainer)
    self.placeView=view
    view:SetAllPoints(self.map.ScrollContainer); view:SetFrameLevel(self.map:GetCanvas():GetFrameLevel()+2000)
    view:SetClipsChildren(true); view:EnableMouse(true); view:EnableMouseWheel(true)
    local bg=view:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(view); bg:SetColorTexture(0,0,0,1)
    view.viewport=CreateFrame("Frame",nil,view)
    view.viewport:SetPoint("TOPLEFT",0,-30); view.viewport:SetPoint("BOTTOMRIGHT",0,0)
    view.viewport:SetClipsChildren(true)
    view.canvas=CreateFrame("Frame",nil,view.viewport); view.canvas:SetSize(1002,668)
    view.textures={}
    view.atlasPins={}
    local playerLayer=CreateFrame("Frame",nil,view.canvas)
    playerLayer:SetAllPoints(view.canvas); playerLayer:SetFrameLevel(view.canvas:GetFrameLevel()+30)
    view.player=playerLayer:CreateTexture(nil,"OVERLAY")
    view.player:SetTexture("Interface\\WorldMap\\WorldMapArrow"); view.player:Hide()
    view.dungeonEntrance=CreateFrame("Button",nil,view.canvas)
    view.dungeonEntrance:SetFrameLevel(view.canvas:GetFrameLevel()+10)
    self:ApplyEntranceIcon(view.dungeonEntrance,"dungeon")
    view.dungeonEntrance:SetScript("OnClick",function() self:OpenPlace(3065) end)
    view.dungeonEntrance:SetScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
        GameTooltip:SetText(InstanceTooltip(3065),1,1,1,1,true); GameTooltip:Show()
    end)
    view.dungeonEntrance:SetScript("OnLeave",function() GameTooltip:Hide() end)
    view.dungeonEntrance:Hide()
    view.gnomerPortals={}
    for i,portal in ipairs(gnomerPortals) do
        local pin=CreateFrame("Button",nil,view.canvas)
        view.gnomerPortals[i]=pin
        pin:SetFrameLevel(view.canvas:GetFrameLevel()+10)
        self:ApplyEntranceIcon(pin,"dungeon")
        pin:SetScript("OnEnter",function(button)
            GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
            GameTooltip:SetText(self:T(portal.name))
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
        pin:Hide()
    end
    view.tramExits={}; self.tramEntrances={}
    for i,stop in ipairs(tramStops) do
        local entrance=CreateFrame("Button",nil,self.map:GetCanvas())
        local exit=CreateFrame("Button",nil,view.canvas)
        entrance:Hide()
        self.tramEntrances[i],view.tramExits[i]=entrance,exit
        exit:SetFrameLevel(view.canvas:GetFrameLevel()+10)
        self:ApplyEntranceIcon(entrance,"tramStop"); self:ApplyEntranceIcon(exit,"passage")
        entrance:RegisterForClicks("LeftButtonUp","RightButtonUp")
        entrance:SetScript("OnClick",function(_,button)
            if button=="RightButton" then
                if IsControlKeyDown() then
                    local x,y=self:GetTramEntrancePosition(i,stop.mapID)
                    self:SetMarkerWaypoint(stop.mapID,x,y,self:T("TRANSIT_TRAM").." - "..self:T(stop.name))
                end
                return
            end
            self:OpenPlace("tram")
        end)
        exit:SetScript("OnClick",function() self:GoToTramCity(stop.mapID) end)
        for _,button in ipairs({entrance,exit}) do
            local label=button==entrance and (self:T("TRANSIT_TRAM").." – "..self:T(stop.name)) or self:T(stop.name)
            button:SetScript("OnEnter",function(owner)
                GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
                GameTooltip:SetText(label,1,1,1,1,true)
                if self.db.tramTimerTest then GameTooltip:AddLine(self:GetTramTimerText(stop.mapID),1,.85,.4,true) end
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave",function() GameTooltip:Hide() end)
            button:Hide()
        end
    end
    view.tramTimerBar=CreateFrame("Frame",nil,view)
    view.tramTimerBar:SetPoint("BOTTOMLEFT",0,0); view.tramTimerBar:SetPoint("BOTTOMRIGHT",0,0)
    view.tramTimerBar:SetHeight(22); view.tramTimerBar:SetFrameLevel(view:GetFrameLevel()+6)
    local timerBG=view.tramTimerBar:CreateTexture(nil,"BACKGROUND")
    timerBG:SetAllPoints(view.tramTimerBar); timerBG:SetColorTexture(0,0,0,.85)
    view.tramTimerText=view.tramTimerBar:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    view.tramTimerText:SetPoint("LEFT",5,0); view.tramTimerText:SetPoint("RIGHT",-5,0)
    view.tramTimerBar:Hide()
    -- Toolbar stays above the independent image canvas, including at high zoom.
    local controls=CreateFrame("Frame",nil,view); controls:SetAllPoints(view)
    controls:SetFrameLevel(view:GetFrameLevel()+5)
    local top=controls:CreateTexture(nil,"BACKGROUND"); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(30); top:SetColorTexture(.02,.02,.02,1)
    view.title=controls:CreateFontString(nil,"OVERLAY","GameFontNormal")
    view.title:SetPoint("TOPLEFT",105,-9)
    local back=CreateFrame("Button",nil,controls,"UIPanelButtonTemplate")
    back:SetPoint("TOPLEFT",4,-3); back:SetSize(95,24); back:SetText(self:T("PLACE_BACK"))
    back:SetScript("OnClick",function() self:ClosePlace() end); view.back=back
    local fit=CreateFrame("Button",nil,controls,"UIPanelButtonTemplate")
    fit:SetPoint("TOPRIGHT",-4,-3); fit:SetSize(90,24); fit:SetText(self:T("PLACE_FIT"))
    fit:SetScript("OnClick",function() view.drag=nil; view.zoom,view.panX,view.panY=1,0,0; self:LayoutPlaceView() end); view.fit=fit
    self:InstallAtlasPanel(view,controls)
    view:SetScript("OnMouseWheel",function(_,delta)
        self:ZoomPlace(delta)
    end)
    view:SetScript("OnMouseDown",function(_,button)
        if button=="RightButton" then self:ClosePlace(); return end
        if button=="LeftButton" then
            local x,y=GetCursorPosition(); view.drag={x=x,y=y,panX=view.panX,panY=view.panY}
        end
    end)
    view:SetScript("OnMouseUp",function() view.drag=nil end)
    view:SetScript("OnHide",function() view.drag=nil end)
    local elapsed=0
    view:SetScript("OnUpdate",function(_,dt)
        if type(view.drag)=="table" then
            if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then
                view.drag=nil
            else
                local x,y=GetCursorPosition(); local scale=view:GetEffectiveScale()
                view.panX=view.panX+(x-view.drag.x)/scale
                view.panY=view.panY+(y-view.drag.y)/scale
                view.drag.x,view.drag.y=x,y
            end
        end
        elapsed=elapsed+dt
        if elapsed>=.05 then elapsed=0; self:LayoutPlaceView() end
    end)
    view:Hide()
    local anchor=CreateFrame("Button",nil,self.map:GetCanvas())
    self.crossings=BuildCrossings(PatchTools.isForever)
    self.crossingPins={}
    local capacity=0
    for _,rows in pairs(self.crossings) do capacity=math.max(capacity,#rows) end
    for i=1,capacity do self.crossingPins[i]=CrossingButton(self,self.map:GetCanvas()) end
    self.dungeonPins={}
    for _,door in ipairs(dungeonDoors) do
        local pin=CreateFrame("Button",nil,self.map:GetCanvas())
        self.dungeonPins[door.id]=pin
        pin:SetScript("OnEnter",function(button)
            GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
            GameTooltip:SetText(InstanceTooltip(door.id))
            if door.choices then GameTooltip:AddLine(InstanceTooltip(door.choices[2]),1,1,1) end
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
        pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
        pin:SetScript("OnClick",function(_,button)
            if button=="RightButton" then
                if IsControlKeyDown() then
                    local regions=self.terrainCatalog[PatchTools.isForever and "forever" or "era"].maps
                    local x,y=DoorPosition(door,door.zone,regions)
                    local title=self:T(names[door.id])
                    if door.choices then title=title.." / "..self:T(names[door.choices[2]]) end
                    self:SetMarkerWaypoint(door.zone,x,y,title)
                end
                return
            end
            if door.choices and (AtlasKey(door.id) or AtlasKey(door.choices[2])) then
                self.raidChoices=door.choices
                if not self.raidDropdown then
                    self.raidDropdown=CreateFrame("Frame","PatchToolsMapsRaidDropdown",self.map,"UIDropDownMenuTemplate")
                    UIDropDownMenu_Initialize(self.raidDropdown,function(_,level)
                        for _,id in ipairs(self.raidChoices) do
                            local item=UIDropDownMenu_CreateInfo()
                            item.text,item.notCheckable,item.disabled=self:T(names[id]),true,not AtlasKey(id)
                            item.func=function() self:OpenPlace(id) end
                            UIDropDownMenu_AddButton(item,level)
                        end
                    end)
                end
                ToggleDropDownMenu(1,nil,self.raidDropdown,pin,0,0)
            elseif AtlasKey(door.id) then self:OpenPlace(door.id)
            elseif self.map:GetMapID()~=door.zone and not InCombatLockdown() then self.map:SetMapID(door.zone) end
        end)
        pin:Hide()
    end
    anchor:Hide()
    self.placeAnchor=anchor
    self:ApplyEntranceIcon(anchor,"dungeon")
    anchor:RegisterForClicks("LeftButtonUp","RightButtonUp")
    anchor:SetScript("OnClick",function(_,button)
        if button=="RightButton" then
            if IsControlKeyDown() then self:SetMarkerWaypoint(1455,.440,.519,self:T(names[3065])) end
            return
        end
        if AtlasKey(3065) then self:OpenPlace(3065)
        elseif self.map:GetMapID()~=1455 and not InCombatLockdown() then self.map:SetMapID(1455) end
    end)
    anchor:SetScript("OnEnter",function()
        GameTooltip:SetOwner(anchor,"ANCHOR_RIGHT")
        GameTooltip:SetText(InstanceTooltip(3065),1,1,1,1,true)
        GameTooltip:Show()
    end)
    anchor:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local driver=CreateFrame("Frame",nil,self.map)
    self.placesDriver=driver
    local time=0
    driver:SetScript("OnUpdate",function(_,dt)
        self:SyncMarkerScale(self.map:GetCanvas(),self.map.ScrollContainer:GetCanvasScale())
        time=time+dt
        if time>=.1 then time=0; self:UpdatePlaceAnchor(); if not self:UseCustomFrame() then self:ClosePlace() end end
    end)
    self.playerPlaceID=self:GetPlayerPlaceID()
    local function RefreshMarkers()
        self:UpdatePlaceAnchor()
        if self.Transit.routes then self.Transit:Draw() end
    end
    self.map:HookScript("OnShow",function()
        RefreshMarkers()
        -- Native OnShow can still change the base map and close custom views.
        -- Select after that layout; never force the map window to open.
        C_Timer.After(0,function()
            if self.map:IsShown() then self:FollowPlayerPlace(true) end
        end)
    end)
    self.map:HookScript("OnHide",function()
        self:ClosePlace()
        self.markerScale=nil
        for pin in pairs(self.markerPixels or {}) do pin:Hide() end
    end)
    hooksecurefunc(self.map,"OnMapChanged",function() self:ClosePlace(); RefreshMarkers() end)
    RefreshMarkers()
end
