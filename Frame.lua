local _, Maps = ...
Maps.frameWidgetAPI=1

-- Alpha chrome surrounds the existing map. Its canvas and data providers stay
-- owned by Blizzard and the addons which created them.
function Maps:UseCustomFrame()
    return PatchTools and (PatchTools.isClassicEra or PatchTools.isForever) and self.db.customFrame
        and not (self.map.IsMaximized and self.map:IsMaximized())
end

function Maps:GetCustomFrameInsets(width)
    local bottom=24
    -- Reserve another row only when an addon actually registered fixed info.
    for _,entry in ipairs(self.frameWidgets or {}) do
        if entry.slot~="buttons" and entry.frame:IsShown() then
            bottom=math.max(bottom,28+math.min(32,entry.frame:GetHeight()))
        end
    end
    return 4,-36-self:GetToolbarLayout(width).extraHeight,-4,bottom+(self.novaRowHeight or 0)
end

function Maps:GetCustomFrameHeight(width)
    local left,top,right,bottom=self:GetCustomFrameInsets(width)
    local layers=C_Map.GetMapArtLayers(self.map:GetMapID())
    local art=layers and layers[1]
    local ratio=(self.originalHeight-50)/(self.originalWidth-30)
    if art and type(art.layerWidth)=="number" and art.layerWidth>0
        and type(art.layerHeight)=="number" and art.layerHeight>0 then
        ratio=art.layerHeight/art.layerWidth
    end
    -- Keep the viewport in the map art's aspect ratio. A fixed outer-window
    -- ratio plus fixed toolbar heights creates a growing letterbox at fit zoom.
    local questWidth,navHeight=0,0
    if self.foreverFrame then
        local quest=self.map.QuestLog
        questWidth=quest and quest:IsShown() and self.map.questLogWidth or 0
        navHeight=28
    end
    return math.max(1,width-left+right-questWidth)*ratio-top+bottom+navHeight
end

local function Allowed(frame)
    return (type(frame)=="table" or type(frame)=="userdata") and type(frame.GetNumPoints)=="function"
        and not (type(frame.IsProtected)=="function" and frame:IsProtected())
end
function Maps:GetToolbarLayout(width)
    width=width or self.map:GetWidth()
    local available=math.max(24,width-18)
    local layout={items={},total=0,extraHeight=0,rows=1}
    for _,entry in ipairs(self.frameWidgets or {}) do
        local widget=entry.frame
        if entry.slot=="buttons" and Allowed(widget) and widget:IsShown() then
            local scale=math.min(1,24/math.max(1,widget:GetHeight()),available/math.max(1,widget:GetWidth()))
            local item={scale=scale,width=widget:GetWidth()*scale}
            layout.items[entry]=item
            layout.total=layout.total+item.width+3
        end
    end
    layout.total=math.max(0,layout.total-3)
    layout.stacked=layout.total>math.max(0,width-247)
    local x,row=0,0
    for _,entry in ipairs(self.frameWidgets or {}) do
        local item=layout.items[entry]
        if item then
            if layout.stacked and x>0 and x+item.width>available then x=0; row=row+1 end
            item.x,item.y=x,row*27
            x=x+item.width+3
        end
    end
    layout.rows=row+1
    layout.width=math.max(1,math.min(layout.total,available))
    if layout.stacked then layout.extraHeight=layout.rows*27 end
    return layout
end
local function Snapshot(frame)
    local entry={frame=frame,parent=frame:GetParent(),points={},scale=frame:GetScale()}
    for i=1,frame:GetNumPoints() do entry.points[i]={frame:GetPoint(i)} end
    return entry
end
local function Restore(entry)
    local frame=entry.frame
    frame:SetParent(entry.parent)
    frame:SetScale(entry.scale)
    frame:ClearAllPoints()
    for _,point in ipairs(entry.points) do frame:SetPoint(unpack(point)) end
end

local function RestoreUnprotected(entry)
    local widget=entry.frame
    -- Combat repair may only restore existing, unprotected children in place.
    -- Never reparent a widget or resize/reposition the protected map here.
    if not Allowed(widget) or widget:GetParent()~=entry.parent then return end
    local changed=widget:GetNumPoints()~=#entry.points
    if not changed then
        for i,point in ipairs(entry.points) do
            local current={widget:GetPoint(i)}
            for j=1,5 do if current[j]~=point[j] then changed=true; break end end
            if changed then break end
        end
    end
    if widget:GetScale()~=entry.scale then widget:SetScale(entry.scale) end
    if not changed then return end
    widget:ClearAllPoints()
    for _,point in ipairs(entry.points) do widget:SetPoint(unpack(point)) end
end

function Maps:RestoreCombatFrame()
    if not self.customControlsPlaced or not self.customFrame then return end
    for _,entry in ipairs(self.frameWidgets or {}) do
        if entry.docked then RestoreUnprotected(entry.docked) end
    end
    if self.combatCanvas then RestoreUnprotected(self.combatCanvas) end
end

-- Addons may register an existing unprotected widget. Never clone its click
-- handlers, change its visibility preference, or move map pins into the dock.
-- Slots: buttons, info-left, info-right.
function Maps:PositionHeaderTooltip(widget)
    if not self.map or not self:UseCustomFrame() or not GameTooltip
        or not GameTooltip:IsOwned(widget) then return end
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("BOTTOM",widget,"TOP",0,6)
    GameTooltip:SetClampedToScreen(true)
end

function Maps:RegisterFrameWidget(id,frame,slot)
    if type(id)~="string" or id=="" or not Allowed(frame) then return false end
    if slot~="buttons" and slot~="info-left" and slot~="info-right" then return false end
    self.frameWidgets=self.frameWidgets or {}
    for _,entry in ipairs(self.frameWidgets) do
        if entry.frame==frame then return entry.id==id end
        if entry.id==id then return false end
    end
    self.frameWidgets[#self.frameWidgets+1]={id=id,frame=frame,slot=slot}
    return true
end

function Maps:DiscoverFrameWidgets()
    self:DiscoverDeathlogControl()
    if not LibStub then return end
    local buttons=LibStub("Krowi_WorldMapButtons-1.4",true)
    if buttons then
        for _,button in ipairs(type(buttons.Buttons)=="table" and buttons.Buttons or {}) do
            -- The library sometimes includes Blizzard's overlay buttons.
            -- Adopt only its own named buttons and ATT's standalone fallback.
            local name=button:GetName()
            if type(name)=="string" and name:match("^Krowi_WorldMapButtons%d+$") then
                self:RegisterFrameWidget(name,button,"buttons")
            end
        end
        -- LibStub upgrades reuse the table but replace its functions. Track
        -- those functions, too, so a later library copy cannot drop our hook.
        if type(buttons.SetPoints)=="function" and self.buttonLibrarySetPoints~=buttons.SetPoints then
            hooksecurefunc(buttons,"SetPoints",function()
                if not (InCombatLockdown and InCombatLockdown()) then self:DiscoverFrameWidgets() end
                self:LayoutCustomFrame()
            end)
            self.buttonLibrarySetPoints=buttons.SetPoints
        end
        if type(buttons.Add)=="function" and self.buttonLibraryAdd~=buttons.Add then
            hooksecurefunc(buttons,"Add",function()
                -- Questie and ATT create their buttons after ADDON_LOADED.
                -- Wait one frame for the caller to finish setting size/art.
                C_Timer.After(0,function()
                    if not (InCombatLockdown and InCombatLockdown()) then
                        self:DiscoverFrameWidgets(); self:LayoutCustomFrame()
                    end
                end)
            end)
            self.buttonLibraryAdd=buttons.Add
        end
    end
    if _G["AllTheThings-WorldMap"] then
        self:RegisterFrameWidget("ATT",_G["AllTheThings-WorldMap"],"buttons")
    end
    local ace=LibStub("AceAddon-3.0",true)
    local silver=ace and ace:GetAddon("SilverDragon",true)
    local ldb=silver and silver:GetModule("LDB",true)
    if ldb and ldb.worldmap then self:RegisterFrameWidget("SilverDragon",ldb.worldmap,"buttons") end
end

function Maps:DiscoverDeathlogControl()
    if not self.map or (InCombatLockdown and InCombatLockdown()) then return end
    local checkbox=_G.DeathlogHeatmapCheckbox
    local container=checkbox and type(checkbox.GetParent)=="function" and checkbox:GetParent()
    -- Deathlog uses the same global name in its own statistics window. Adopt
    -- only the world-map container, never that other checkbox or any heatmap pin.
    if not self.deathlogControl and Allowed(container) and Allowed(checkbox)
        and container:GetParent()==self.map:GetCanvas() and container.heatmap_checkbox==checkbox then
        local control={container=container,checkbox=checkbox}
        local broker=LibStub and LibStub("LibDataBroker-1.1",true)
        local data=broker and broker:GetDataObjectByName("Deathlog")
        local registered,button=self:RegisterMapAction("Deathlog.heatmap",{
            style="minimap",
            icon=data and data.icon or "Interface\\TARGETINGFRAME\\UI-TargetingFrame-Skull",
            tooltip=function()
                return self:T("DEATHLOG_HEATMAP",self:T(checkbox:GetChecked() and "STATE_ON" or "STATE_OFF"))
            end,
            isShown=function() return container:IsShown() and checkbox:IsShown() end,
            isActive=function() return checkbox:GetChecked()==true end,
            onClick=function(_,mouseButton)
                if mouseButton~="LeftButton" or (InCombatLockdown and InCombatLockdown()) then return end
                -- Run Deathlog's current handler; it owns the setting and refresh.
                local click=checkbox:GetScript("OnClick")
                if click then click(checkbox,"LeftButton") end
            end,
        })
        if registered then control.button=button; self.deathlogControl=control end
    end
    self:LayoutDeathlogControl(self:UseCustomFrame())
    self:UpdateMapActions()
end

function Maps:LayoutDeathlogControl(enabled)
    local control=self.deathlogControl
    if not control then return end
    local container,checkbox=control.container,control.checkbox
    if enabled then
        if not control.original then
            control.original={alpha=container:GetAlpha(),mouse=checkbox:IsMouseEnabled()}
        end
        -- Keep Deathlog's native anchors, parent and Show/Hide state untouched.
        container:SetAlpha(0); checkbox:EnableMouse(false)
    elseif control.original then
        container:SetAlpha(control.original.alpha); checkbox:EnableMouse(control.original.mouse)
        control.original=nil
    end
end

-- General questing range when the Classic client supplies no player levels.
-- Use the main progression band rather than isolated high-level encounters.
local zoneRanges={
    [1411]={1,12}, [1412]={1,12}, [1413]={10,30},
    [1416]={34,40}, [1417]={30,44}, [1418]={35,45}, [1419]={47,60},
    [1420]={1,13}, [1421]={10,24}, [1422]={52,60}, [1423]={55,60},
    [1424]={20,45}, [1425]={43,51}, [1426]={1,12}, [1427]={45,52},
    [1428]={50,60}, [1429]={1,11}, [1430]={55,60}, [1431]={18,35},
    [1432]={10,23}, [1433]={14,27}, [1434]={30,50}, [1435]={35,45},
    [1436]={10,20}, [1437]={18,35}, [1438]={1,12}, [1439]={10,22},
    [1440]={18,32}, [1441]={25,37}, [1442]={18,30}, [1443]={31,40},
    [1444]={42,52}, [1445]={35,45}, [1446]={41,54}, [1447]={47,55},
    [1448]={48,60}, [1449]={51,56}, [1450]={10,16}, [1451]={55,60}, [1452]={52,60},
}
local foreverRanges={
    [1416]={34,41}, [1426]={1,13}, [1435]={34,45}, [1441]={25,38},
    [1442]={18,32}, [1443]={31,45}, [1446]={40,54}, [1447]={47,60}, [1450]={10,20},
    [2482]={55,60}, [2521]={1,13}, [2665]={1,13}, [2548]={36,47}, [2652]={38,45},
}
local levelText={}
local function ZoneLevel(id)
    if (issecretvalue and issecretvalue(id)) or not id then return end
    if levelText[id]~=nil then return levelText[id] or nil end
    local range=PatchTools.isForever and foreverRanges[id] or zoneRanges[id]
    if not range and not (PatchTools.isForever and id==2524) then return end
    local lo,hi=range and range[1],range and range[2]
    if C_Map.GetMapLevels then
        local ok,a,b=pcall(C_Map.GetMapLevels,id)
        if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b)))
            and type(a)=="number" and type(b)=="number" and a>=1 and a<=b and b<=60
            and not (a==1 and b==60) then lo,hi=a,b end
    end
    if not lo then levelText[id]=false; return end
    local label=(LEVEL or Maps:T("ATLAS_LEVEL")).." "..lo..(lo==hi and "" or "–"..hi)
    levelText[id]=label
    return label
end

-- Keep the overlay independent of Blizzard's label provider and of map zoom.
function Maps:UpdateZoneHover()
    local overlay=self.zoneHover
    local map,scroll=self.map,self.map.ScrollContainer
    local id=map:GetMapID()
    local text
    if (id==1414 or id==1415) and C_Map.GetMapInfoAtPosition and scroll:IsMouseOver()
        and not (self.placeView and self.placeView:IsShown()) then
        local source=scroll.GetNormalizedCursorPosition and scroll or map
        if source.GetNormalizedCursorPosition then
            local x,y=source:GetNormalizedCursorPosition()
            if not (issecretvalue and (issecretvalue(x) or issecretvalue(y)))
                and x and y and x>=0 and x<=1 and y>=0 and y<=1 then
                local info=C_Map.GetMapInfoAtPosition(id,x,y)
                text=ZoneLevel(info and info.mapID)
            end
        end
    end
    if text~=overlay.current then
        overlay.current=text
        overlay.label:SetText(text or "")
        overlay.label:SetShown(text~=nil)
    end
end

local function InstallZoneHover(self,map)
    local overlay=CreateFrame("Frame",nil,map)
    self.zoneHover=overlay
    overlay:SetAllPoints(map.ScrollContainer)
    overlay:SetFrameLevel(map.ScrollContainer:GetFrameLevel()+20)
    overlay:EnableMouse(false)
    overlay.label=overlay:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    overlay.label:SetPoint("TOP",0,-36)
    if overlay.label.SetShadowOffset then overlay.label:SetShadowOffset(1,-1) end
    overlay.label:Hide()
    local elapsed=0
    overlay:SetScript("OnHide",function() overlay.current=nil; overlay.label:Hide() end)
    overlay:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed<.08 then return end
        elapsed=0
        self:UpdateZoneHover()
    end)
end

function Maps:InstallCustomFrame(map)
    if not (PatchTools and (PatchTools.isClassicEra or PatchTools.isForever)) then return end
    local frame=CreateFrame("Frame",nil,map,"BackdropTemplate")
    self.customFrame=frame
    InstallZoneHover(self,map)
    frame:Hide()
    frame:SetAllPoints(map)
    frame:SetFrameLevel(map:GetFrameLevel()+1)
    frame:EnableMouse(false)
    -- Use Blizzard's XML close handler directly. A secure action child would
    -- implicitly protect the entire map and prevent combat layout restoration.
    -- Parent this ordinary native close button to the map, not the chrome.
    local close=CreateFrame("Button","PatchToolsMapsModernCloseButton",map,"UIPanelCloseButton")
    self.customCloseButton=close
    close:SetSize(32,32); close:SetScale(1)
    close:SetPoint("TOPRIGHT",map,"TOPRIGHT",-4,-3)
    close:SetFrameLevel(map:GetFrameLevel()+30)
    close:SetFrameStrata("TOOLTIP")
    close:RegisterForClicks("LeftButtonUp")
    local listed=false
    for _,name in ipairs(UISpecialFrames) do if name=="WorldMapFrame" then listed=true; break end end
    if not listed then tinsert(UISpecialFrames,"WorldMapFrame") end
    if WorldMapFrameCloseButton then
        self.nativeCloseAppearance={alpha=WorldMapFrameCloseButton:GetAlpha(),mouse=WorldMapFrameCloseButton:IsMouseEnabled()}
    end
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10,
        insets={left=2,right=2,top=2,bottom=2}})
    frame:SetBackdropColor(.055,.045,.035,1)
    frame:SetBackdropBorderColor(.48,.37,.23,1)
    local header=CreateFrame("Button",nil,frame)
    header:SetPoint("TOPLEFT",9,-4)
    header:SetHeight(26); header:RegisterForDrag("LeftButton")
    self.customHeader=header
    header:RegisterForClicks("RightButtonUp")
    header:SetScript("OnClick",function(_,button)
        if button=="RightButton" then self:ToggleOpacityPopup(header) end
    end)
    header:SetScript("OnEnter",function()
        GameTooltip:SetOwner(header,"ANCHOR_TOP"); GameTooltip:SetText(self:T("OPACITY_SHORTCUT")); GameTooltip:Show()
        self:PositionHeaderTooltip(header)
    end)
    header:SetScript("OnLeave",function() GameTooltip:Hide() end)
    header:HookScript("OnDragStart",function() if self.opacityPopup then self.opacityPopup:Hide() end end)
    frame.titleMeasure=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
    frame.titleMeasure:Hide()
    frame.title=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
    frame.title:SetPoint("LEFT",0,0); frame.title:SetPoint("RIGHT",-4,0)
    frame.title:SetJustifyH("LEFT"); frame.title:SetText("PatchToolsMaps")
    local dock=CreateFrame("Frame",nil,frame)
    dock:SetPoint("TOPRIGHT",map,"TOPRIGHT",-70,-4); dock:SetSize(1,26)
    dock:SetFrameLevel(map:GetFrameLevel()+20)
    frame.buttons=dock
    header:SetPoint("TOPRIGHT",dock,"TOPLEFT",-8,0)
    local footer=CreateFrame("Frame",nil,frame)
    footer:SetPoint("BOTTOMLEFT",9,5); footer:SetPoint("BOTTOMRIGHT",-24,5); footer:SetHeight(14)
    footer:SetFrameLevel(map:GetFrameLevel()+20)
    frame.footer=footer
    frame.coordinates=footer:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    frame.coordinates:SetPoint("TOPLEFT",0,0); frame.coordinates:SetPoint("TOPRIGHT",0,0)
    frame.coordinates:SetJustifyH("LEFT")
    self.frameControls={}
    for _,control in ipairs({WorldMapFrameCloseButton,map.MaximizeMinimizeFrame}) do
        if Allowed(control) then self.frameControls[#self.frameControls+1]=Snapshot(control) end
    end
    self.frameArt={}
    for _,region in pairs({MiniBorderLeft,MiniBorderRight,MiniWorldMapTitle}) do
        if region and type(region.GetAlpha)=="function" then
            self.frameArt[#self.frameArt+1]={region=region,alpha=region:GetAlpha()}
        end
    end
    if PatchTools.isForever then self:InstallForeverFrame(map) end
    -- Read-only coordinate updates; never change another addon's options.
    local elapsedTotal=0
    frame:SetScript("OnUpdate",function(_,elapsed)
        elapsedTotal=elapsedTotal+elapsed
        if elapsedTotal<.15 then return end
        elapsedTotal=0
        self:UpdateFrameCoordinates()
        if self.foreverFrame then self:UpdateForeverPresentation() end
        if InCombatLockdown and InCombatLockdown() then self:RestoreCombatFrame() end
        local actionsChanged=self:UpdateMapActions()
        if self:UpdateNovaTimers() or actionsChanged then self:Refresh() end
    end)
end

function Maps:UpdateFrameCoordinates()
    local frame=self.customFrame
    if not frame or not self:UseCustomFrame() then return end
    local mapID=self.map:GetMapID()
    local info=mapID and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local name=info and info.name or WORLD_MAP or "PatchToolsMaps"
    local level=not (self.placeView and self.placeView:IsShown()) and ZoneLevel(mapID)
    if level then
        local full=name.."  |cfffff0c0"..level.."|r"
        if frame.measuredTitle~=full then
            frame.titleMeasure:SetText(full)
            frame.measuredTitle=full
        end
        if frame.titleMeasure:GetStringWidth()<=self.customHeader:GetWidth()-8 then name=full end
    end
    frame.title:SetText(name)
    local player,cursor="—","—"
    local playerMap=C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local position=playerMap and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(playerMap,"player")
    if position then
        local x,y=position:GetXY()
        if x and y then
            local zone=C_Map.GetMapInfo(playerMap)
            player=string.format("%.1f, %.1f",x*100,y*100)
            if playerMap~=self.map:GetMapID() and zone then player=player.." ("..zone.name..")" end
        end
    end
    local scroll=self.map.ScrollContainer
    if scroll and scroll:IsMouseOver() and type(scroll.GetNormalizedCursorPosition)=="function" then
        local x,y=scroll:GetNormalizedCursorPosition()
        if x and y and x>=0 and x<=1 and y>=0 and y<=1 then cursor=string.format("%.1f, %.1f",x*100,y*100) end
    end
    frame.coordinates:SetText(self:T("FRAME_COORDS",player,cursor))
end

function Maps:LayoutCustomFrame()
    if not self.customFrame or self.layingOutFrame then return end
    if not self:CanUseMapInCombat() then self:RestoreCombatFrame(); return end
    self.layingOutFrame=true
    local enabled=self:UseCustomFrame()
    if not enabled and self.opacityPopup then self.opacityPopup:Hide() end
    self:LayoutDeathlogControl(enabled)
    self:UpdateMapActions()
    self:UpdateNovaTimers()
    self.customFrame:SetShown(enabled)
    self.customCloseButton:SetShown(enabled)
    if self.foreverFrame then self:LayoutForeverFrame(enabled) end
    if WorldMapFrameCloseButton and self.nativeCloseAppearance then
        WorldMapFrameCloseButton:SetAlpha(enabled and 0 or self.nativeCloseAppearance.alpha)
        WorldMapFrameCloseButton:EnableMouse(not enabled and self.nativeCloseAppearance.mouse)
    end
    for _,entry in ipairs(self.frameArt) do entry.region:SetAlpha(enabled and 0 or entry.alpha) end
    if enabled then
        for _,entry in ipairs(self.frameControls) do
            entry.frame:SetScale(1); entry.frame:ClearAllPoints()
            entry.frame:SetPoint("TOPRIGHT",self.map,"TOPRIGHT",entry.frame==WorldMapFrameCloseButton and -4 or -35,-3)
        end
        self.customControlsPlaced=true
    elseif self.customControlsPlaced then
        for _,entry in ipairs(self.frameControls) do
            Restore(entry)
            local maximized=self.map.IsMaximized and self.map:IsMaximized()
            entry.frame:SetScale(entry.scale*(maximized and 1 or self.windowDB.scale))
        end
        self.customControlsPlaced=nil
    end
    local toolbar=self:GetToolbarLayout()
    if enabled then
        local _,_,_,bottom=self:GetCustomFrameInsets()
        self.customFrame.footer:SetHeight(bottom-10)
        local dock=self.customFrame.buttons
        dock:ClearAllPoints()
        dock:SetPoint("TOPRIGHT",self.map,"TOPRIGHT",toolbar.stacked and -9 or -70,toolbar.stacked and -30 or -4)
        dock:SetSize(toolbar.width,toolbar.rows*27)
        self.customHeader:ClearAllPoints()
        self.customHeader:SetPoint("TOPLEFT",self.customFrame,"TOPLEFT",9,-4)
        if toolbar.stacked then self.customHeader:SetPoint("TOPRIGHT",self.map,"TOPRIGHT",-70,-4)
        else self.customHeader:SetPoint("TOPRIGHT",dock,"TOPLEFT",-8,0) end
    end
    local left,right=0,0
    for _,entry in ipairs(self.frameWidgets or {}) do
        if Allowed(entry.frame) then
            if enabled then
                entry.original=entry.original or Snapshot(entry.frame)
                local widget=entry.frame
                local item=toolbar.items[entry]
                local scale=item and item.scale or 1
                widget:SetScale(scale)
                -- Native map overlays call methods on GetParent(). Their
                -- anchors may use our dock, but their owner must remain the map.
                if not entry.keepParent then
                    widget:SetParent(entry.slot=="buttons" and self.customFrame.buttons or self.customFrame.footer)
                end
                widget:ClearAllPoints()
                if entry.slot=="buttons" then
                    widget:SetPoint("TOPLEFT",self.customFrame.buttons,"TOPLEFT",item and item.x/scale or 0,item and -item.y/scale or 0)
                elseif entry.slot=="info-left" then
                    widget:SetPoint("BOTTOMLEFT",self.customFrame.footer,"BOTTOMLEFT",left,self.novaRowHeight or 0)
                    if widget:IsShown() then left=left+widget:GetWidth()+8 end
                else
                    widget:SetPoint("BOTTOMRIGHT",self.customFrame.footer,"BOTTOMRIGHT",-right,self.novaRowHeight or 0)
                    if widget:IsShown() then right=right+widget:GetWidth()+8 end
                end
                entry.docked=Snapshot(widget)
            elseif entry.original then Restore(entry.original); entry.original=nil; entry.docked=nil end
        end
    end
    self.combatCanvas=enabled and Snapshot(self.map.ScrollContainer) or nil
    if enabled then self:UpdateFrameCoordinates() end
    self.layingOutFrame=nil
end
