local _, Maps = ...
local function Label(parent,text,y,font)
    local label=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT",0,y); label:SetWidth(570); label:SetJustifyH("LEFT"); label:SetText(text)
    return label
end
function Maps:BuildOptions(parent)
    local root=parent
    local general=CreateFrame("Frame",nil,root); general:SetAllPoints(root)
    local detail=CreateFrame("Frame",nil,root); detail:SetAllPoints(root); detail:Hide()
    local trace=CreateFrame("Frame",nil,root); trace:SetAllPoints(root); trace:Hide()
    local function Tab(text,x,target)
        local button=CreateFrame("Button",nil,root,"UIPanelButtonTemplate")
        button:SetPoint("TOPLEFT",x,0); button:SetSize(180,25); button:SetText(self:T(text))
        button:SetScript("OnClick",function() general:Hide(); detail:Hide(); trace:Hide(); target:Show(); self:UpdateOptions() end)
        return button
    end
    local generalTab=Tab("MAP_GENERAL",0,general)
    local detailTab=Tab("TERRAIN_TITLE",190,detail)
    Tab("TRACE_TITLE",380,trace)
    parent=general
    local checks={}
    local function Check(key,text,y,inverted,panel)
        local parent=panel or parent
        local box=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
        box:SetPoint("TOPLEFT",0,y)
        local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
        label:SetPoint("LEFT",box,"RIGHT",4,0); label:SetWidth(530); label:SetJustifyH("LEFT"); label:SetText(self:T(text))
        box:SetScript("OnClick",function(b)
            if (key=="extendedZoom" or key=="rememberZoom") and PatchTools.isForever and not self.pinInputGuard then return end
            local value=b:GetChecked()==true
            if inverted then value=not value end
            if key=="transportSync" then self:SetTransportSync(value) else self.db[key]=value end
            if key=="tomtomCanvas" then self:UpdateWaypointClick(); self:UpdateOptions(); return end
            if key=="mapTrace" and not value then self:ClearMapTrace() end
            if key=="followPlayerZone" and not value then self.zoneFollowPending=nil end
            if key=="extendedZoom" then self:ZoomSettingsChanged() else self:Refresh() end
            self:UpdateOptions()
        end)
        checks[key]=box
    end
    Check("movable","MOVABLE",-35)
    Check("resizable","RESIZE",-65)
    Label(parent,self:T("WINDOW_HINT"),-103)
    Check("extendedZoom","ZOOM",-140)
    local zoomHint=Label(parent,"",-180)
    Check("followPlayerZone","FOLLOW_ZONE",-220)
    Label(parent,self:T("FOLLOW_ZONE_HINT"),-255)
    Label(parent,self:T("MODE"),-285,"GameFontNormal")
    local mode=CreateFrame("Frame","PatchToolsMapsRevealDropdown",parent,"UIDropDownMenuTemplate")
    mode:SetPoint("TOPLEFT",-16,-305)
    UIDropDownMenu_SetWidth(mode,350)
    local modes={{"classic","CLASSIC"},{"mist","MIST"},{"full","FULL"}}
    UIDropDownMenu_Initialize(mode,function(_,level)
        for _,entry in ipairs(modes) do
            local value=entry[1]
            local info=UIDropDownMenu_CreateInfo()
            info.text,info.value=self:T(entry[2]),value
            info.checked=self.db.mode==value
            info.func=function() self.db.mode=value; self:Refresh(); self:UpdateOptions() end
            UIDropDownMenu_AddButton(info,level)
        end
    end)
    Label(parent,self:T("VISUAL"),-345)
    if PatchTools.isClassicEra or PatchTools.isForever then
        Check("customFrame","FRAME_CLASSIC_OPTION",-370,true)
        Label(parent,self:T("FRAME_CLASSIC_HINT"),-410)
    end
    local opacityText=Label(parent,"",-435,"GameFontNormal")
    local opacity=CreateFrame("Slider","PatchToolsMapsOpacitySlider",parent,"OptionsSliderTemplate")
    opacity:SetPoint("TOPLEFT",4,-460); opacity:SetWidth(350)
    opacity:SetMinMaxValues(0,100); opacity:SetValueStep(1); opacity:SetObeyStepOnDrag(true)
    PatchToolsMapsOpacitySliderLow:SetText("0%"); PatchToolsMapsOpacitySliderHigh:SetText("100%")
    opacity:SetScript("OnValueChanged",function(_,value)
        if not self.updatingOpacity then self:SetMapTransparency(math.floor(value+.5)/100) end
    end)
    self:BindOpacitySlider(opacity)
    local status=Label(parent,"",-495)
    local reset=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    reset:SetPoint("TOPLEFT",0,-525); reset:SetSize(350,27); reset:SetText(self:T("RESET"))
    local export=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    export:SetPoint("TOPLEFT",365,-525); export:SetSize(195,27); export:SetText(self:T("TRACE_EXPORT"))
    export:SetScript("OnClick",function() self:OpenMapTrace() end)
    local scale=Label(parent,"",-558)
    reset:SetScript("OnClick",function() self:ResetMap(); self:UpdateOptions() end)
    Label(detail,self:T("TERRAIN_TITLE"),-45,"GameFontNormal")
    local terrain=CreateFrame("Frame","PatchToolsMapsTerrainDropdown",detail,"UIDropDownMenuTemplate")
    terrain:SetPoint("TOPLEFT",-16,-68); UIDropDownMenu_SetWidth(terrain,350)
    local terrainModes={{"off","TERRAIN_OFF"},{"zoom","TERRAIN_ZOOM"},{"always","TERRAIN_ALWAYS"}}
    UIDropDownMenu_Initialize(terrain,function(_,level)
        for _,entry in ipairs(terrainModes) do
            local value=entry[1]; local info=UIDropDownMenu_CreateInfo()
            info.text,info.value=self:T(entry[2]),value
            info.checked=self:GetTerrainMode()==value
            info.func=function() self:SetTerrainMode(value) end
            UIDropDownMenu_AddButton(info,level)
        end
    end)
    local terrainStartText=Label(detail,"",-125,"GameFontNormal")
    local terrainStart=CreateFrame("Slider","PatchToolsMapsTerrainStartSlider",detail,"OptionsSliderTemplate")
    terrainStart:SetPoint("TOPLEFT",4,-155); terrainStart:SetWidth(350)
    terrainStart:SetMinMaxValues(25,350); terrainStart:SetValueStep(5); terrainStart:SetObeyStepOnDrag(true)
    PatchToolsMapsTerrainStartSliderLow:SetText("25%"); PatchToolsMapsTerrainStartSliderHigh:SetText("350%")
    terrainStart:SetScript("OnValueChanged",function(_,value)
        if self.updatingTerrain then return end
        self.db.terrainStart=math.max(25,math.min(350,math.floor(value/5+.5)*5))/100
        self:RefreshTerrain(); self:UpdateOptions()
    end)
    Label(detail,self:T("TERRAIN_START_HINT"),-200)
    Label(detail,self:T("TERRAIN_SCOPE_HINT"),-270)
    Check("rememberZoom","REMEMBER_ZOOM",-425,false,detail)
    Check("transportPins","TRANSIT_PINS",-350,false,detail)
    Check("transportSync","TRANSIT_SYNC",-385,false,detail)
    Check("shareArrivals","SHARE_ARRIVALS",-460,false,detail)
    Check("tomtomCanvas","TOMTOM_CANVAS",-495,false,detail)
    Check("mapTrace","TRACE_ENABLE",-45,false,trace)
    Label(trace,self:T("TRACE_INFO"),-95)
    local function Action(key,x,fn)
        local button=CreateFrame("Button",nil,trace,"UIPanelButtonTemplate")
        button:SetPoint("TOPLEFT",x,-175); button:SetSize(180,25)
        button:SetText(self:T(key)); button:SetScript("OnClick",fn)
        return button
    end
    local copy=Action("TRACE_COPY",0,function()
        self:OpenMapTrace()
    end)
    Action("TRACE_CLEAR",190,function() self:ClearMapTrace() end)
    self.optionsUI={copy=copy,checks=checks,mode=mode,status=status,scale=scale,reset=reset,opacity=opacity,opacityText=opacityText,zoomHint=zoomHint,
        terrain=terrain,terrainStart=terrainStart,terrainStartText=terrainStartText,general=general,detail=detail,generalTab=generalTab,detailTab=detailTab}
    root:SetScript("OnShow",function() self:UpdateOptions() end)
    self:UpdateOptions()
end
function Maps:UpdateOptions()
    local ui=self.optionsUI
    if not ui then return end
    for key,box in pairs(ui.checks) do
        local value=self.db[key]
        if key=="shareArrivals" then
            if self.db.transportSync==false then box:Disable() else box:Enable() end
        end
        if key=="customFrame" then value=not value end
        if (key=="extendedZoom" or key=="rememberZoom") and PatchTools.isForever and not self.pinInputGuard then
            value=false
            box:Disable()
        elseif key=="extendedZoom" or key=="rememberZoom" then
            box:Enable()
        end
        box:SetChecked(value)
    end
    ui.zoomHint:SetText(self:T(PatchTools.isForever and not self.pinInputGuard and "ZOOM_NATIVE_HINT" or "ZOOM_HINT"))
    local labels={classic="CLASSIC",mist="MIST",full="FULL"}
    UIDropDownMenu_SetText(ui.mode,self:T(labels[self.db.mode] or "MIST"))
    local terrainLabels={off="TERRAIN_OFF",zoom="TERRAIN_ZOOM",always="TERRAIN_ALWAYS"}
    UIDropDownMenu_SetText(ui.terrain,self:T(terrainLabels[self:GetTerrainMode()]))
    self.updatingTerrain=true
    ui.terrainStart:SetValue(self:GetTerrainStart()*100)
    ui.terrainStartText:SetText(self:T("TERRAIN_START",math.floor(self:GetTerrainStart()*100+.5)))
    if self:GetTerrainMode()=="zoom" then ui.terrainStart:Enable() else ui.terrainStart:Disable() end
    self.updatingTerrain=nil
    self.updatingOpacity=true
    local transparency=math.floor(self:GetMapTransparency()*100+.5)
    if self.opacityDragSlider~=ui.opacity then ui.opacity:SetValue(transparency) end
    ui.opacityText:SetText(self:T("TRANSPARENCY",transparency))
    self.updatingOpacity=nil
    ui.scale:SetText(self:T("SCALE",math.floor(self.windowDB.scale*100+.5)))
    local _,catalogSource=self:GetCatalogSelection()
    local statusKey=catalogSource=="fallback" and "CATALOG_FALLBACK" or self:GetCatalogBuild() and "STATUS" or "CATALOG_MISSING"
    ui.status:SetText(self:T(statusKey,tostring(select(2,GetBuildInfo()))))
end
