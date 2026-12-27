local addon, Maps = ...
local events=CreateFrame("Frame")
for _,event in ipairs({"ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","MAP_EXPLORATION_UPDATED","DISPLAY_SIZE_CHANGED","CVAR_UPDATE",
    "ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA","PLAYER_ENTERING_WORLD"}) do
    events:RegisterEvent(event)
end
function Maps:Refresh(rebuildZoom)
    if rebuildZoom then self.zoomPending=true end
    if not self.map then self:Attach(); return end
    local start=self.db.mapTrace and debugprofilestop and debugprofilestop()
    self:TraceMapStep("Refresh")
    if self.customFrame and not (InCombatLockdown and InCombatLockdown()) then self:DiscoverFrameWidgets() end
    if InCombatLockdown and InCombatLockdown() then self:RestoreCombatWindow() end
    self:CaptureScrollSecurity("before window refresh")
    if self.resetPending then self:ResetWindow() else self:ApplyWindow() end
    self:TraceMapStep("Layout")
    self:CaptureScrollSecurity("after window refresh")
    if InCombatLockdown and InCombatLockdown() then self:RestoreCombatWindow(); self:RestoreCombatFrame() end
    self:ApplyMapOpacity()
    if self.foreverFrame and self.foreverFrame.viewportDirty and not (InCombatLockdown and InCombatLockdown()) then
        self.foreverFrame.viewportDirty=nil
        self:QueueForeverViewportRefresh()
    end
    if self.zoomPending and not (InCombatLockdown and InCombatLockdown()) and self.map:IsShown()
        and self.map.ScrollContainer and type(self.map.ScrollContainer.zoomLevels)=="table"
        and #self.map.ScrollContainer.zoomLevels>0 then
        self.zoomPending=nil
    end
    if self.resetViewPending and not self.zoomPending and not (InCombatLockdown and InCombatLockdown()) and self:CanChangeWindow() and self.map:IsShown()
        and self:GetReadyLayerIndex() then
        local scroll=self.map.ScrollContainer
        if scroll and type(scroll.ResetZoom)=="function" then
            if PatchTools and PatchTools.isForever and type(scroll.OnCanvasSizeChanged)=="function" then
                -- ResetMap closes the window below. Its next native opening
                -- rebuilds zoom after our spacer hook prepared the geometry.
                self:ClearExtraZoom()
            elseif securecallfunction then securecallfunction(scroll.ResetZoom,scroll,true)
            else scroll:ResetZoom(true) end
            self.resetViewPending=nil
        end
    end
    if self.closeAfterReset and not (InCombatLockdown and InCombatLockdown()) then
        self.closeAfterReset=nil
        if self.map:IsShown() then
            if HideUIPanel then
                if securecallfunction then securecallfunction(HideUIPanel,self.map) else HideUIPanel(self.map) end
            else self.map:Hide() end
        end
    end
    self:RefreshReveal()
    self:UpdateOptions()
    if start then self:RecordMapMetric("Refresh",start) end
end
function Maps:Attach()
    if self.map or (InCombatLockdown and InCombatLockdown()) or not WorldMapFrame or not WorldMapFrame.GetCanvas then return end
    self.map=WorldMapFrame
    self.map:HookScript("OnHide",function() self:TraceMapStep("Hide") end)
    self.map:HookScript("OnShow",function() self:TraceMapStep("Show") end)
    self:TraceMapStep("Attach")
    self:InstallZoneFollow()
    if PatchTools then
        PatchTools.diagnosticProviders=PatchTools.diagnosticProviders or {}
        PatchTools.diagnosticProviders.PatchToolsMaps=function() return self:BuildZoomStatus() end
    end
    if PatchTools and PatchTools.isForever then self:StartScrollSecurity() end
    self:InstallCombatPinInput()
    self:InstallWaypointClick()
    self:InstallCustomFrame(self.map)
    self:CaptureScrollSecurity("after custom frame setup")
    self:InstallWindow(self.map)
    if self.InstallTerrainPrototype then self:InstallTerrainPrototype() end
    if self.InstallPlaces then self:InstallPlaces() end
    self:CaptureScrollSecurity("after window setup")
    local function Reveal() self:ClearExtraZoom(); self:RefreshReveal() end
    for _,method in ipairs({"OnMapChanged","OnCanvasSizeChanged"}) do
        if type(self.map[method])=="function" then hooksecurefunc(self.map,method,Reveal) end
    end
    if type(self.map.OnMapChanged)=="function" then
        self.zoomMapID=self.map:GetMapID()
        hooksecurefunc(self.map,"OnMapChanged",function()
            self:TraceMapStep("MapChange")
            local destination=self.map:GetMapID()
            local changed=self.zoomMapID~=destination or self.followFitDestination==destination
                or (self.rightClickOrigin and self.rightClickOrigin~=destination)
            self.zoomMapID=destination
            if changed then
                self.zoomRestoreTicket=nil
                self.fitMapID=destination
            end
            local ticket={}
            self.mapChangeTicket=ticket
            C_Timer.After(0,function()
                if self.mapChangeTicket~=ticket or self.map:GetMapID()~=destination then return end
                if self.customFrame and self:UseCustomFrame() and self.map:IsShown() then self:Refresh() end
                self.mapChangeTicket=nil
                if self.fitMapID==destination then
                    self.fitMapID=nil
                    self:QueueRememberedZoom(true)
                end
            end)
        end)
    end
    if type(self.map.RefreshMaskableTextures)=="function" then
        hooksecurefunc(self.map,"RefreshMaskableTextures",function() self:UpdateRevealMasks() end)
    end
    if type(self.map.OnCanvasScaleChanged)=="function" then
        local lastLayer
        hooksecurefunc(self.map,"OnCanvasScaleChanged",function()
            self:SyncMarkerScale(self.map:GetCanvas(),self.map.ScrollContainer:GetCanvasScale())
            local layer=self:GetReadyLayerIndex()
            if layer and layer~=lastLayer then lastLayer=layer; self:RefreshReveal() end
        end)
    end
    if self.map:IsShown() then self:Refresh(true); self:QueueRememberedZoom() end
end
function Maps:Initialize()
    if self.initialized then return end
    local PT=_G.PatchTools
    if not PT or not PT.extensionAPI or PT.extensionAPI<1 then
        print("PatchToolsMaps: "..self:T("API")); return
    end
    if type(PatchToolsMapsDB)~="table" then PatchToolsMapsDB={} end
    self.db=PatchToolsMapsDB
    if type(PatchToolsMapsCharacterDB)~="table" then
        PatchToolsMapsCharacterDB={scale=self.db.scale,x=self.db.x,y=self.db.y}
    end
    self.windowDB=PatchToolsMapsCharacterDB
    if type(self.windowDB.scale)~="number" then self.windowDB.scale=1 end
    for key,value in pairs({mapTrace=true,movable=true,resizable=true,extendedZoom=true,followPlayerZone=true,zoneCrossings=true,tomtomCanvas=true,rememberZoom=true,centerOnZoom=false,followPlayer=false,mode="mist"}) do
        if type(self.db[key])~=type(value) then self.db[key]=value end
    end
    -- Earlier versions forced Forever to native chrome without offering a
    -- choice. Migrate that forced value once; later explicit choices survive.
    if PT.isForever and not self.db.foreverFrameAvailable then
        self.db.customFrame=true
        self.db.foreverFrameAvailable=true
    end
    if type(self.db.customFrame)~="boolean" then self.db.customFrame=true end
    if self.db.mode~="classic" and self.db.mode~="mist" and self.db.mode~="full" then self.db.mode="mist" end
    local scale=self.windowDB.scale
    self.windowDB.scale=scale==scale and scale<math.huge and math.max(.6,scale) or 1
    for _,key in ipairs({"x","y"}) do
        local value=self.windowDB[key]
        if type(value)~="number" or value~=value or math.abs(value)==math.huge then self.windowDB[key]=nil end
    end
    if not self.windowDB.x or not self.windowDB.y then self.windowDB.x,self.windowDB.y=nil,nil end
    if type(self.db.knownOverlays)~="table" then self.db.knownOverlays={} end
    for key,value in pairs(self.db.knownOverlays) do
        if type(value)~="table" then self.db.knownOverlays[key]=nil end
    end
    self.initialized=PT:RegisterOptionsPage("maps",self:T("TITLE"),function(parent) self:BuildOptions(parent) end)
    if self.initialized then
        SLASH_PATCHTOOLSMAPS1="/ptmaps"
        SLASH_PATCHTOOLSMAPS2="/patchtoolsmaps"
        SlashCmdList.PATCHTOOLSMAPS=function(message)
            if (message or ""):lower():match("^%s*report%s*$") then
                self:OpenMapTrace()
            elseif (message or ""):lower():match("^%s*debug%s*$") then
                if PT.OpenSuiteReport then PT:OpenSuiteReport()
                elseif PT.OpenDebugReport then PT:OpenDebugReport()
                else PT:Print(PT.locale=="deDE" and "Für den Diagnosebericht bitte PatchTools aktualisieren." or "Update PatchTools to use the diagnostic report.") end
            elseif (message or ""):lower():match("^%s*taint%s*$") then
                self:ToggleScrollSecurity()
            elseif (message or ""):lower():match("^%s*transport") then
                self:TransportCommand((message or ""):lower():match("^%s*transport%s*(.-)%s*$"))
            elseif (message or ""):lower():match("^%s*tram[%s]*") then
                self:TramRecordingCommand((message or ""):lower():match("^%s*tram%s*(.-)%s*$") or "help")
            elseif (message or ""):lower():match("^%s*status%s*$") then
                self:PrintZoomStatus()
            elseif (message or ""):lower():match("^%s*trace%s*$") then
                self:PrintScrollSecurityOrigin()
            elseif (message or ""):lower():match("^%s*terrain%s*$") then
                self:ToggleTerrainPrototype()
            elseif (message or ""):lower():match("^%s*reset%s*$") then
                self:ResetMap()
                PT:Print(self:T(InCombatLockdown and InCombatLockdown() and "RESET_PENDING" or "RESET_DONE"))
            else PT:OpenOptions(); PT:SelectOptionsPage("maps") end
        end
        PT.reportMaps=self
        self:InstallMapTrace()
        self:InstallTransit()
        self:InstallTramTimer()
        self:InstallTramRecorder()
        self:Attach()
    end
end
events:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        if not (issecretvalue and issecretvalue(name)) and name==addon then
            Maps:TraceMapStep(event=="ADDON_ACTION_BLOCKED" and "Blocked" or "Forbidden",true)
            Maps:QueueMapFault(event)
            Maps:RecordMapMetric(event)
        end
        return
    end
    if event=="ADDON_LOADED" and name==addon then Maps:Initialize()
    elseif Maps.initialized then
        if event=="PLAYER_REGEN_DISABLED" then
            Maps:TraceMapStep("CombatStart")
            if Maps.resizeGrip and not Maps:CanChangeWindow() then
                Maps:FinishResize()
                Maps.moveDriver:SetScript("OnUpdate",nil); Maps.moving=nil; Maps.extraZoomScale=nil
            end
        elseif event=="ADDON_LOADED" or event=="PLAYER_LOGIN" then
            Maps:Attach()
            if Maps.customFrame and not (InCombatLockdown and InCombatLockdown())
                and (event=="PLAYER_LOGIN" or Maps.map:IsShown()) then
                Maps:DiscoverFrameWidgets(); Maps:LayoutCustomFrame()
                if event=="PLAYER_LOGIN" then Maps:ApplyWindow() end
            end
        elseif event=="CVAR_UPDATE" then
            if type(name)=="string" and name:lower():gsub("_","")=="worldmapopacity" then
                Maps:ApplyMapOpacity(); Maps:UpdateOptions(); Maps:UpdateOpacityPopup()
            end
        elseif event=="PLAYER_REGEN_ENABLED" then
            if Maps.faultPending then Maps:RemindMapTrace() end
            Maps:TraceMapStep("CombatEnd")
            -- InstallWindow already refreshes on show. Preserve delayed attachment and explicit resets.
            if not Maps.map or Maps.map:IsShown() or Maps.resetPending or Maps.closeAfterReset then
                Maps:Refresh()
            else
                Maps:TraceMapStep("Deferred")
            end
            Maps:FlushZoneFollow(); Maps:FlushTramDestination()
        elseif event=="ZONE_CHANGED" or event=="ZONE_CHANGED_INDOORS" or event=="ZONE_CHANGED_NEW_AREA" or event=="PLAYER_ENTERING_WORLD" then
            Maps:TraceMapStep("Zone")
            Maps:PlayerZoneChanged()
        elseif event=="DISPLAY_SIZE_CHANGED" then Maps:Refresh()
        elseif event=="MAP_EXPLORATION_UPDATED" then Maps:RefreshReveal() end
    end
end)
