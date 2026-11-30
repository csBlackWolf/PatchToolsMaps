local _, Maps = ...

-- Experimental imagery only: Blizzard retains the canvas, coordinates, pins,
-- navigation and input handlers. No native zoom fields are written here.
function Maps:TerrainAvailable()
    local product=PatchTools and (PatchTools.isForever and "forever" or PatchTools.isClassicEra and "era")
    local catalog=product and self.terrainCatalog and self.terrainCatalog[product]
    return catalog and catalog.maps[self.map:GetMapID()]
end

function Maps:GetTerrainMode()
    if not self.db.terrainPrototype then return "off" end
    return self.db.terrainMode=="always" and "always" or "zoom"
end

function Maps:GetTerrainStart()
    local value=self.db.terrainStart
    if type(value)~="number" or value~=value then return 1 end
    return math.max(.25,math.min(3.5,value))
end

function Maps:SetTerrainMode(mode)
    self.db.terrainPrototype=mode~="off"
    if mode~="off" then self.db.terrainMode=mode=="always" and "always" or "zoom" end
    self:RefreshTerrain(); self:UpdateMapActions(); self:UpdateOptions()
end

function Maps:ApplyMapImageTile(texture,row)
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT",row.x,-row.y)
    texture:SetSize(row.width,row.height)
    texture:SetTexCoord(row.u0,row.u1,row.v0,row.v1)
    -- WMO minimaps use the building's local axes. Their client-derived
    -- placement becomes a quad; the owning frame clips the map edges.
    if texture.SetVertexOffset then
        local q=row.quad
        local base={{0,0},{0,row.height},{row.width,0},{row.width,row.height}}
        for corner=1,4 do
            local dx=q and q[corner*2-1]-row.x-base[corner][1] or 0
            local dy=q and -(q[corner*2]-row.y-base[corner][2]) or 0
            texture:SetVertexOffset(corner,dx,dy)
        end
    end
    texture:SetTexture(row.id,nil,nil,"TRILINEAR")
    texture:Show()
end

function Maps:RefreshTerrain()
    local frame=self.terrainFrame
    if not frame then return end
    local data=self:TerrainAvailable()
    local scroll=self.map.ScrollContainer
    local minimum=scroll and scroll.zoomLevels and scroll.zoomLevels[1] and scroll.zoomLevels[1].scale
    local scale=minimum and scroll:GetCanvasScale()
    local maximum=minimum and scroll:GetScaleForMaxZoom()
    local mode=self:GetTerrainMode()
    local alpha=0
    if data and self:UseCustomFrame() and mode~="off" then
        if mode=="always" then alpha=1
        elseif type(maximum)=="number" and maximum>0 and maximum<math.huge and type(scale)=="number" then
            alpha=math.max(0,math.min(1,(scale/maximum-self:GetTerrainStart())/.5))
        end
    end
    if alpha<=0 then frame:Hide(); return end
    if InCombatLockdown and InCombatLockdown() and frame:IsProtected() then return end
    -- Explored parchment is itself a native pin, above the canvas base level.
    -- Read its assigned level instead of assuming canvas+2 is above map artwork.
    -- Change only our own frame; native pin ordering/input remains untouched.
    local manager=self.map.GetPinFrameLevelsManager and self.map:GetPinFrameLevelsManager()
    local exploration=manager and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_EXPLORATION")
    local level=type(exploration)=="number" and exploration+1 or self.map:GetCanvas():GetFrameLevel()+2
    if frame:GetFrameLevel()~=level then frame:SetFrameLevel(level) end
    local layers=C_Map.GetMapArtLayers(self.map:GetMapID())
    local layer=layers and layers[self:GetReadyLayerIndex() or 1]
    if not layer then frame:Hide(); return end
    local key=tostring(data)..":"..layer.layerWidth..":"..layer.layerHeight
    if self.terrainLayoutKey~=key then
        local plan=self.TerrainGeometry.Plan(data.tiles,data.bounds,layer.layerWidth,layer.layerHeight)
        for i,row in ipairs(plan) do
            local texture=self.terrainTextures[i]
            if not texture then texture=frame:CreateTexture(nil,"ARTWORK"); self.terrainTextures[i]=texture end
            self:ApplyMapImageTile(texture,row)
        end
        for i=#plan+1,#self.terrainTextures do self.terrainTextures[i]:Hide() end
        self.terrainLayoutKey=key
    end
    self.terrainBackground:SetShown(data.interior==true)
    frame:SetAlpha(alpha); frame:Show()
end

function Maps:ToggleTerrainPrototype()
    self:SetTerrainMode(self.db.terrainPrototype and "off" or (self.db.terrainMode or "zoom"))
    PatchTools:Print(self:T(self.db.terrainPrototype and "TERRAIN_ENABLED" or "TERRAIN_DISABLED"))
end

function Maps:InstallTerrainPrototype()
    if self.terrainFrame or not self.TerrainGeometry then return end
    local canvas=self.map:GetCanvas()
    local frame=CreateFrame("Frame",nil,canvas)
    self.terrainFrame,self.terrainTextures=frame,{}
    frame:SetAllPoints(canvas); frame:EnableMouse(false)
    frame:SetClipsChildren(true)
    local background=frame:CreateTexture(nil,"BACKGROUND")
    background:SetAllPoints(frame); background:SetColorTexture(0,0,0,1); background:Hide()
    self.terrainBackground=background
    -- Above parchment/reveal tiles; native map pins use the pin-level manager.
    frame:SetFrameLevel(canvas:GetFrameLevel()+2)
    frame:Hide()
    local driver=CreateFrame("Frame",nil,self.map)
    self.terrainDriver=driver
    local elapsed=0
    driver:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<.05 then return end
        elapsed=0; self:RefreshTerrain()
    end)
    self.map:HookScript("OnHide",function() frame:Hide() end)
    hooksecurefunc(self.map,"OnMapChanged",function() frame:Hide() end)
    self:RegisterMapAction("PatchToolsMaps.terrain",{
        icon="Interface\\Icons\\INV_Misc_Map_01",
        isShown=function() return self:TerrainAvailable()~=nil end,
        isActive=function() return self.db.terrainPrototype==true end,
        tooltip=function() return self:T("TERRAIN_TOOLTIP") end,
        onClick=function() self:ToggleTerrainPrototype() end,
    })
end
