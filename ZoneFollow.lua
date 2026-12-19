local _, Maps = ...

function Maps:GetPlayerMapID()
    return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

function Maps:FlushZoneFollow()
    local pending=self.zoneFollowPending
    if not pending then return end
    if not self.db.followPlayerZone or not self.map or not self.map:IsShown()
        or (self.placeView and self.placeView:IsShown())
        or self.map:GetMapID()~=pending.from then
        self.zoneFollowPending=nil
        return
    end
    if InCombatLockdown and InCombatLockdown() then return end
    self.zoneFollowPending=nil
    -- A loading screen may briefly have no best map. Only use a confirmed
    -- current location; never take a stale queued destination after a teleport.
    local current=self:GetPlayerMapID()
    if current and current~=pending.from then
        -- Carry an overview across the border without overwriting the
        -- destination's saved zoom for later manual visits.
        local scroll=self.map.ScrollContainer
        local first=scroll and scroll.zoomLevels and scroll.zoomLevels[1]
        local scale=first and scroll:GetCanvasScale()
        if scale and first.scale and scale<=first.scale+.000001 then
            self.followFitDestination=current
        end
        self.map:SetMapID(current)
        self.followFitDestination=nil
        if self.db.mapTrace then self:CheckMap("ZoneFollow",self.map:GetMapID()==current) end
    end
end

function Maps:PlayerZoneChanged()
    if self.FollowPlayerPlace then self:FollowPlayerPlace(false) end
    local current=self:GetPlayerMapID()
    if not current then return end
    local previous=self.playerMapID
    self.playerMapID=current
    if current==previous then return end
    local displayed=self.map and self.map:GetMapID()
    local pending=self.zoneFollowPending
    if self.db.followPlayerZone and self.map and self.map:IsShown()
        and not (self.placeView and self.placeView:IsShown())
        and (displayed==previous or (pending and displayed==pending.from)) then
        self.zoneFollowPending={from=displayed}
        self:FlushZoneFollow()
    else
        self.zoneFollowPending=nil
    end
end

function Maps:InstallZoneFollow()
    self.playerMapID=self:GetPlayerMapID()
    self.map:HookScript("OnHide",function() self.zoneFollowPending=nil end)
    -- Remember the location when the window opens; opening it never navigates
    -- away from a map that the player deliberately selected.
    self.map:HookScript("OnShow",function() self.playerMapID=self:GetPlayerMapID() or self.playerMapID end)
end
