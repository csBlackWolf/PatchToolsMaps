local _, Maps = ...

local travel={ship={0,.5,0,.5},zeppelin={.5,1,0,.5},tram={0,.5,.5,1},shipStop={.5,1,.5,1},
    zeppelinStop={0,.5,0,1},tramStop={.5,1,0,1}}

-- Native atlases verified in both clients. Era keeps capitalized portal names;
-- SetAtlas resolves each client's own sheet layout and resolution.
function Maps:ApplyEntranceIcon(button,kind)
    local era=PatchTools and PatchTools.isClassicEra
    local dungeon=era and "Dungeon" or "dungeon"
    local raid=era and "Raid" or "raid"
    local atlas=kind=="dungeon" and dungeon or kind=="raid" and raid or "poi-door"
    button.entranceKind=kind
    button.icon=rawget(button,"icon") or button:CreateTexture(nil,"ARTWORK")
    button.icon:SetAllPoints(button)
    if travel[kind] then
        local sheet=(kind=="tramStop" or kind=="zeppelinStop") and "Stations" or "Transport"
        button.icon:SetTexture("Interface\\AddOns\\PatchToolsMaps\\Media\\"..sheet)
        button.icon:SetTexCoord(unpack(travel[kind]))
    else button.icon:SetAtlas(atlas,false) end
    button.icon:SetDesaturated(false)
    local badge=kind=="dungeonApproach" and dungeon or kind=="raidApproach" and raid
    if badge then
        button.entranceBadge=rawget(button,"entranceBadge") or button:CreateTexture(nil,"OVERLAY")
        button.entranceBadge:SetAtlas(badge,false); button.entranceBadge:Show()
    elseif rawget(button,"entranceBadge") then button.entranceBadge:Hide() end
    self:SizeEntranceIcon(button,1)
end

function Maps:SizeEntranceIcon(button,scale,overview,canvas)
    if type(scale)~="number" or scale<=0 then scale=1 end
    local portal=button.entranceKind=="dungeon" or button.entranceKind=="raid"
    local size=overview and (button.entranceKind=="tramStop" and 22 or 16) or portal and 32 or button.entranceKind=="tramStop" and 32 or 20
    if canvas and portal then
        size=overview and (self.map:GetMapID()==947 and 16 or 24) or 36
    end
    if canvas then self:SizeMarker(button,canvas,size,scale)
    else button:SetSize(size/scale,size/scale); button.ptmSize=nil end
    if rawget(button,"entranceBadge") then
        local badgeSize=overview and 14 or 20
        button.entranceBadge:SetSize(badgeSize/scale,badgeSize/scale)
        button.entranceBadge:ClearAllPoints()
        button.entranceBadge:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",(overview and 5 or 8)/scale,-3/scale)
    end
end

-- Share the exploration reference even before the first terrain refresh.
function Maps:TerrainLevel()
    local manager=self.map.GetPinFrameLevelsManager and self.map:GetPinFrameLevelsManager()
    local exploration=manager and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION")
    return type(exploration)=="number" and exploration+1 or self.map:GetCanvas():GetFrameLevel()+2
end

function Maps:WorldMarkerLevel()
    local level=self:TerrainLevel()
    local terrain=self.terrainFrame
    if terrain and terrain:IsShown() then level=math.max(level,terrain:GetFrameLevel()) end
    return level+1
end

-- Keep only our own buttons here. Zoom changes need no route projection,
-- artwork lookup, or enumeration of native and third-party pins.
local function Resize(pin,pixels,scale)
    local size=pixels/scale
    if pin.ptmSize~=size then
        pin:SetSize(size,size)
        pin.ptmSize=size
        if Maps.db.mapTrace and pin.GetWidth then
            Maps:CheckMap("MarkerSize",math.abs(pin:GetWidth()*scale-pixels)<.1)
        end
    end
end

function Maps:SizeMarker(pin,canvas,pixels,scale)
    self.markerPixels=self.markerPixels or {}
    self.markerPixels[pin]=pixels
    pin.ptmCanvas=canvas
    Resize(pin,pixels,scale)
end

function Maps:SyncMarkerScale(canvas,scale)
    if not self.markerPixels or type(scale)~="number" or scale<=0 then return end
    if canvas==self.map:GetCanvas() then
        if self.markerScale==scale then return end
        self.markerScale=scale
    end
    for pin,pixels in pairs(self.markerPixels) do
        if pin.ptmCanvas==canvas and pin:IsShown() then Resize(pin,pixels,scale) end
    end
end

-- Always pass zone coordinates, even when the button is on a continent.
function Maps:SetMarkerWaypoint(zone,x,y,title)
    if not zone or not x or not y or x<0 or x>1 or y<0 or y>1 then return false end
    if TomTom and type(TomTom.AddWaypoint)=="function" and type(TomTom.SetCrazyArrow)=="function" then
        local opts={title=title,source="PatchToolsMaps",crazy=false}
        local ok,uid=pcall(TomTom.AddWaypoint,TomTom,zone,x,y,opts)
        -- AddWaypoint returns an existing waypoint without activating its arrow.
        local success,result
        if ok and uid then success,result=pcall(TomTom.SetCrazyArrow,TomTom,uid,opts.arrivaldistance or 10,title) end
        local accepted=success and result~=false
        if self.db.mapTrace then self:CheckMap("TomTom",not not accepted) end
        if accepted then return true end
    end
    if not (C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates)
        or (C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(zone)) then
        if self.db.mapTrace then self:CheckMap("WaypointUnavailable") end
        return false
    end
    local point=UiMapPoint.CreateFromCoordinates(zone,x,y)
    local ok,result=pcall(C_Map.SetUserWaypoint,point)
    if self.db.mapTrace then self:CheckMap("BlizzardPin",ok and result~=false) end
    if not ok or result==false then return false end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint,true)
    end
    return true
end
