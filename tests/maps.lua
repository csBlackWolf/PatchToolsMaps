
local dropdownItems={}
function UIDropDownMenu_SetWidth(frame,width) frame.dropdownWidth=width end
function UIDropDownMenu_Initialize(frame,fn) frame.dropdownInitialize=fn end
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_AddButton(info) dropdownItems[#dropdownItems+1]=info end
function UIDropDownMenu_SetText(frame,text) frame.dropdownText=text end
local function OpenDropdown(frame)
    dropdownItems={}; frame.dropdownInitialize(frame,1); return dropdownItems
end
local frames={}
unpack=table.unpack or unpack
function GetTime() return 100 end
local combat=false
local secureHardwareClick=false
local escapeTarget
local UpdateSecureBindings=function() end
local function HasTemplate(widget,name)
    local template=rawget(widget,'template')
    return type(template)=='string' and template:find(name,1,true)~=nil
end
local cursorX,cursorY=100,100
local function Widget(parent)
    local w={parent=parent,scripts={},events={},shown=true,width=1000,height=700,scale=1,points={},frameLevel=1}
    local methods={}
    function methods:SetScript(k,v)
        assert(not (HasTemplate(self,'SecureActionButtonTemplate') and k=='OnClick'),
            'do not replace the secure click handler with addon Lua')
        self.scripts[k]=v
    end
    function methods:HookScript(k,v)
        local old=self.scripts[k]
        self.scripts[k]=function(...) if old then old(...) end; v(...) end
    end
    function methods:RegisterEvent(k) self.events[k]=true end
    function methods:SetSize(x,y)
        assert(not (combat and self:IsProtected()),'do not resize protected frames in combat')
        self.width,self.height=x,y
    end
    function methods:SetWidth(x) self.width=x end
    function methods:SetHeight(y) self.height=y end
    function methods:GetWidth() return self.width end
    function methods:GetHeight() return self.height end
    function methods:GetSize() return self.width,self.height end
    function methods:SetPoint(...)
        assert(not (combat and self:IsProtected()),'do not reanchor protected frames in combat')
        self.points[#self.points+1]={...}
    end
    function methods:ClearAllPoints() self.points={} end
    function methods:GetNumPoints() return #self.points end
    function methods:GetPoint(i) return unpack(self.points[i]) end
    function methods:GetParent() return self.parent end
    function methods:SetOwner(owner,anchor) self.owner,self.anchor=owner,anchor end
    function methods:IsOwned(owner) return self.owner==owner end
    function methods:SetParent(parent) self.parent=parent end
    function methods:GetName() return rawget(self,"name") end
    function methods:IsProtected()
        if rawget(self,"protected")==true then return true end
        for _,child in ipairs(frames) do
            if HasTemplate(child,'SecureActionButtonTemplate') then
                local parent=rawget(child,'parent')
                while parent do
                    if parent==self then return true end
                    parent=rawget(parent,'parent')
                end
            end
        end
        return false
    end
    function methods:GetAlpha() return rawget(self,"alpha") or 1 end
    function methods:SetClipsChildren(value) self.clipsChildren=value end
    function methods:SetVertexOffset(index,x,y)
        assert(index>=1 and index<=4,'texture vertex indices are one-based')
        self.vertexOffsets=rawget(self,'vertexOffsets') or {}; self.vertexOffsets[index]={x,y}
    end
    function methods:IsMouseOver() return false end
    function methods:IsMouseEnabled() return rawget(self,"mouse")==true end
    function methods:SetPassThroughButtons(...) self.passed={...} end
    function methods:EnableMouse(value) self.mouse=value end
    function methods:GetScript(key) return self.scripts[key] end
    function methods:SetAttribute(key,value)
        assert(not combat,'secure button setup must happen outside combat')
        self.attributes=rawget(self,'attributes') or {}; self.attributes[key]=value
    end
    function methods:GetAttribute(key) local attributes=rawget(self,'attributes'); return attributes and attributes[key] end
    function methods:Click(button,down)
        if HasTemplate(self,'SecureActionButtonTemplate') then
            if down then return end
            assert(self:GetAttribute('useOnKeyDown')==false)
            assert(self:GetAttribute('type')=='click')
            local previous=secureHardwareClick; secureHardwareClick=true
            self:GetAttribute('clickbutton'):Click(button or 'LeftButton')
            secureHardwareClick=previous
        elseif HasTemplate(self,'UIPanelCloseButton') then
            if down then return end
            local previous=secureHardwareClick; secureHardwareClick=true
            HideUIPanel(self:GetParent())
            secureHardwareClick=previous
        elseif self.scripts.OnClick then self.scripts.OnClick(self,button or 'LeftButton',down) end
    end
    function methods:GetTextColor() return unpack(rawget(self,"textColor") or {1,1,1,1}) end
    function methods:SetTextColor(...) self.textColor={...} end
    function methods:GetFont() return 'Fonts/test.ttf',rawget(self,'fontSize') or 12 end
    function methods:GetRegions() return unpack(rawget(self,"regions") or {}) end
    function methods:IsObjectType(kind) return rawget(self,"objectType")==kind end
    function methods:GetTexture() return rawget(self,"texture") end
    function methods:GetScale() return self.scale end
    function methods:SetRotation(value) self.rotation=value end
    function methods:SetAtlas(value) self.atlas=value end
    function methods:SetScale(s) self.scale=s end
    function methods:SetClampedToScreen(v) self.clamped=v end
    function methods:EnableMouseWheel(v) self.wheelEnabled=v end
    function methods:IsMouseWheelEnabled() return self.wheelEnabled==true end
    function methods:GetEffectiveScale() return self.scale end
    function methods:GetFrameLevel() return self.frameLevel end
    function methods:SetFrameLevel(value) self.frameLevel=value end
    function methods:GetLeft() return 100 end
    function methods:GetTop() return 700 end
    function methods:SetText(s) self.text=s end
    function methods:SetValue(value)
        self.value=value
        if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value) end
    end
    function methods:GetStringWidth() return #(self.text or "")*7 end
    function methods:GetText() return self.text end
    function methods:Disable() self.enabled=false end
    function methods:SetChecked(s) self.checked=s end
    function methods:GetChecked() return self.checked end
    function methods:Show() self.shown=true; if self.scripts.OnShow then self.scripts.OnShow(self) end; UpdateSecureBindings() end
    function methods:Hide() self.shown=false; if self.scripts.OnHide then self.scripts.OnHide(self) end; UpdateSecureBindings() end
    function methods:SetShown(v) if v then self:Show() else self:Hide() end end
    function methods:IsShown() return self.shown end
    function methods:CreateFontString() return Widget(self) end
    function methods:CreateTexture() return Widget(self) end
    function methods:CreateLine() return Widget(self) end
    function methods:SetStartPoint(point,relativeTo,x,y) assert(type(relativeTo)=='table'); self.start={point,relativeTo,x,y} end
    function methods:SetEndPoint(point,relativeTo,x,y) assert(type(relativeTo)=='table'); self.finish={point,relativeTo,x,y} end
    function methods:SetDesaturated(v) self.desaturated=v end
    function methods:SetVertexColor(r,g,b) self.vertexColor={r,g,b} end
    function methods:SetAlpha(v) self.alpha=v end
    function methods:SetTexture(v) self.texture=v end
    function methods:AddMaskTexture(v) self.mask=v end
    function methods:RemoveMaskTexture(v) assert(self.mask==v); self.mask=nil end
    function methods:SetTexCoord(...) self.texCoord={...} end
    function methods:StartMoving() self.isMoving=true end
    function methods:StopMovingOrSizing() self.isMoving=false end
    setmetatable(w,{__index=function(_,key) return methods[key] or function() end end})
    return w
end
UpdateSecureBindings=function()
    for _,widget in ipairs(frames) do
        if HasTemplate(widget,'SecureHandlerShowHideTemplate') then
            local visible,current=true,widget
            while current do
                if not rawget(current,'shown') then visible=false; break end
                current=rawget(current,'parent')
            end
            if visible~=(rawget(widget,'secureVisible')==true) then
                widget.secureVisible=visible
                local code=widget:GetAttribute(visible and '_onshow' or '_onhide')
                if code then
                    local handle={}
                    function handle:GetName() return widget:GetName() end
                    function handle:SetBindingClick(priority,key,name,button)
                        assert(priority==true and key=='ESCAPE' and name==widget:GetName())
                        escapeTarget={frame=widget,button=button}
                    end
                    function handle:ClearBindings()
                        if escapeTarget and escapeTarget.frame==widget then escapeTarget=nil end
                    end
                    assert(load(code,'secure visibility snippet','t',{self=handle}))()
                end
            end
        end
    end
end
local function PressEscape()
    if not escapeTarget then
        for _,name in ipairs(UISpecialFrames) do
            local frame=_G[name]
            if frame and frame:IsShown() then
                local previous=secureHardwareClick; secureHardwareClick=true
                HideUIPanel(frame); secureHardwareClick=previous
                return true
            end
        end
        return false
    end
    escapeTarget.frame:Click(escapeTarget.button)
    return true
end
function CreateFrame(_,name,parent,template)
    local w=Widget(parent); w.TitleText=Widget(w); frames[#frames+1]=w
    w.template=template
    if name then _G[name]=w end
    if template=='OptionsSliderTemplate' then
        for _,suffix in ipairs({'Low','High','Text'}) do _G[name..suffix]=Widget(w) end
    end
    return w
end
UIParent=Widget(); UIParent:SetSize(1920,1080)
UISpecialFrames={}; SlashCmdList={}; tinsert=table.insert
function GetLocale() return os.getenv('PATCHTOOLS_TEST_LOCALE') or 'enUS' end
local era = os.getenv('PATCHTOOLS_TEST_CLIENT') == 'era'
local build = era and 70003 or 70532
local fixtureArt = era and 1194 or 2031
function GetBuildInfo()
    if era then return '1.15.9','70003','',11509 end
    return '1.60.1','70532','',16001
end
function InCombatLockdown() return combat end
function GetCursorPosition() return cursorX,cursorY end
local panelCloses=0
function HideUIPanel(frame)
    assert(not combat or secureHardwareClick,'insecure HideUIPanel is blocked during combat')
    panelCloses=panelCloses+1; frame:Hide()
end
local secureCalls=0
function securecallfunction(fn,...)
    assert(not combat,'native UI calls must wait for combat to end')
    secureCalls=secureCalls+1
    return fn(...)
end
local secureMethodCalls=0
function securecallmethod(object,method,...)
    assert(not combat,'native method barrier does not grant combat permission')
    secureMethodCalls=secureMethodCalls+1
    local fn=rawget(object,method)
    assert(type(fn)=='function','method barrier uses raw method lookup')
    return fn(object,...)
end
function hooksecurefunc(object,key,fn)
    local original=object[key]
    object[key]=function(...)
        local result=table.pack(original(...))
        fn(...)
        return table.unpack(result,1,result.n)
    end
end
C_Timer={After=function(_,fn) fn() end}
local function Event(event,name)
    local copy={unpack(frames)}
    for _,frame in ipairs(copy) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame,event,name) end
    end
end
local PT={db={sellBlocklist={},sellAllowlist={},phaseLead=60,phaseDuration=10},modules={},version='0.7.0-local.1'}
_G.PatchTools=PT
function PT:Print(s) self.lastMessage=s end
function PT:SetOption(k,v) self.db[k]=v end
function PT:OpenOptions() self.options:Show() end
local base=BASE_PATH or 'PatchTools-next/PatchTools/'
assert(loadfile(base..'Client.lua'))('PatchTools',PT)
assert(loadfile(base..'Locales.lua'))('PatchTools',PT)
assert(loadfile(base..'Extensions.lua'))('PatchTools',PT)
assert(loadfile(base..'Options.lua'))('PatchTools',PT)
-- Without the module there are no map controls or navigation entry.
PT:CreateOptions()
local legacyPlaceholder=PT.mapsPlaceholder
if legacyPlaceholder then
    assert(PT.optionPages.maps==legacyPlaceholder)
    PT:SelectOptionsPage('maps'); assert(legacyPlaceholder:IsShown())
else
    assert(not PT.optionPages.maps and not PT.optionNavigation.maps)
    assert(PT:SelectOptionsPage('maps')==false)
end
PT:SelectOptionsPage('general')
assert(PT:SelectOptionsPage('missing')==false and PT.optionPages.general:IsShown())
PatchToolsMapsDB={customFrame=false,foreverFrameAvailable=true,scale=1,x=.2,y=.8}
local Maps={}
for _,name in ipairs({'Locales.lua','OverlayData.lua','GeneratedCatalog.lua','GeneratedCatalogForever70790.lua','GeneratedCatalogEra.lua','GeneratedCatalogEra70576.lua','CatalogCompatibility.lua','Reveal.lua','DeferredPinInput.lua','CombatPins.lua','Zoom.lua','Nova.lua','Opacity.lua','Forever.lua','Frame.lua','Actions.lua','Window.lua','Options.lua','TerrainGeometry.lua','TerrainCatalog.lua','InteriorCatalog.lua','PlaceCatalog.lua','GnomereganCatalog.lua','Terrain.lua','EntranceIcons.lua','AtlasCenters.lua','AtlasPanel.lua','Places.lua','ZoneFollow.lua','Transit.lua','TransitMapUtils.lua','TransportCatalog.lua','TransitComm.lua','TransitPins.lua','TramTimer.lua','TramRecorder.lua','MapTrace.lua','Core.lua'}) do
    assert(loadfile(MAPS_PATH..name))('PatchToolsMaps',Maps)
end
Event('ADDON_LOADED','PatchToolsMaps')
assert(Maps.initialized and Maps.db.mode=='mist' and PT.optionPages.maps)
assert(Maps.db.extendedZoom==true,'new installations enable map zoom by default')
assert(Maps.windowDB==PatchToolsMapsCharacterDB and Maps.windowDB.x==.2 and Maps.windowDB.y==.8)
assert(PT.optionPages.maps and not PT.mapsPlaceholder)
if legacyPlaceholder then assert(not legacyPlaceholder:IsShown()) end
assert(PT.optionNavigation.maps.points[1][3]>PT.optionNavigation.about.points[1][3])
assert(not PT:RegisterOptionsPage('maps','Duplicate',function() error('duplicate builder ran') end))
assert(not PT:RegisterOptionsPage('about','Reserved',function() end))
assert(not Maps.map)
PT:SelectOptionsPage('maps'); assert(PT.optionPages.maps:IsShown())
assert(Maps.optionsUI.checks.movable.checked==true)
if era then
    local classic=Maps.optionsUI.checks.customFrame
    assert(classic:GetChecked()==true)
    classic:SetChecked(false); classic.scripts.OnClick(classic); assert(Maps.db.customFrame==true)
    assert(classic:GetChecked()==false)
    classic:SetChecked(true); classic.scripts.OnClick(classic); assert(Maps.db.customFrame==false)
else
    assert(Maps.optionsUI.checks.customFrame,'Forever offers the same frame choice')
end
local revealChoices=OpenDropdown(Maps.optionsUI.mode)
assert(#revealChoices==3 and revealChoices[2].checked)
for i,value in ipairs({'classic','mist','full'}) do
    revealChoices[i].func(); assert(Maps.db.mode==value)
end
revealChoices[2].func()
assert(Maps.db.mode=='mist' and Maps.optionsUI.mode.dropdownText==Maps:T('MIST'))
-- Early registration, before options exist, uses the same interface.
local early={}
assert(loadfile(base..'Extensions.lua'))('PatchTools',early)
local mounted=0
assert(early:RegisterOptionsPage('early','Early',function() mounted=mounted+1 end))
assert(#early.extraOptionsPages==1 and mounted==0)
-- Blizzard's world map may load after the optional addon.
local explored={}
local artID=55
local layer={layerWidth=512,layerHeight=256,tileWidth=256,tileHeight=256}
C_Map={GetMapArtID=function() return artID end,GetMapArtLayers=function() return {layer} end}
C_MapExplorationInfo={GetExploredMapTextures=function() return explored end}
local map=Widget(UIParent)
function map:AddCanvasClickHandler(handler,priority)
    assert(priority>90 and not rawget(self,'waypointClick'))
    self.waypointClick=handler
end
WorldMapFrame=map
local nativeDragCalls=0
if era then
    -- Native Era XML: fixed border textures in MiniBorderFrame, with the title
    -- drag area and window controls parented directly to WorldMapFrame.
    map.MiniBorderFrame=Widget(map)
    MiniBorderLeft=Widget(map.MiniBorderFrame); MiniBorderLeft:SetSize(512,512)
    MiniBorderLeft:SetPoint('TOPLEFT',map.MiniBorderFrame,'TOPLEFT',12,0)
    MiniBorderRight=Widget(map.MiniBorderFrame); MiniBorderRight:SetSize(128,512)
    MiniBorderRight:SetPoint('LEFT',MiniBorderLeft,'RIGHT',0,0)
    WorldMapFrameCloseButton=Widget(map)
    map.MaximizeMinimizeFrame=Widget(map)
    WorldMapTitleButton=Widget(map)
    WorldMapTitleButton:SetSize(544,22)
    WorldMapTitleButton:SetPoint('TOPLEFT',MiniBorderLeft,'TOPLEFT',0,0)
    WorldMapScreenAnchor=Widget(UIParent)
    WorldMapScreenAnchor:SetPoint('TOPLEFT',UIParent,'TOPLEFT',-9999,9999)
    WorldMapTitleButton:SetScript('OnDragStart',function() nativeDragCalls=nativeDragCalls+1 end)
    WorldMapTitleButton:SetScript('OnUpdate',function() end)
end
if not era then
    map.BorderFrame=Widget(map); map.BorderFrame:EnableMouse(true)
    map.BorderFrame:SetFrameLevel(500)
    map.BorderFrame.MaximizeMinimizeFrame=Widget(map.BorderFrame)
    map.BorderFrame.MaximizeMinimizeFrame:SetFrameLevel(501)
    map.TitleCanvasSpacerFrame=Widget(map)
    map.NavBar=Widget(map)
    local navArt=Widget(map.NavBar); navArt.objectType='Texture'
    map.NavBar.regions={navArt}
    map.NavBar.homeButton=Widget(map.NavBar); map.NavBar.homeButton.text=Widget(map.NavBar.homeButton)
    map.NavBar.navList={map.NavBar.homeButton}
    map.WorldMapTrackingOptionsButton=Widget(map)
    map.WorldMapTrackingOptionsButton:SetSize(32,32)
    function map:TriggerEvent(event) self.lastNativeEvent=event end
    map.WorldMapTrackingOptionsButton:SetScript('OnClick',function(button)
        button:GetParent():TriggerEvent('NativeFilterClick')
        map.filterClicked=true
    end)
    map.WorldMapTrackingPinButton=Widget(map)
    map.WorldMapTrackingPinButton:SetSize(32,32)
    map.WorldMapTrackingPinButton:SetScript('OnHide',function(button)
        button:GetParent():TriggerEvent('WaypointLocationToggleUpdate')
    end)
    map.SidePanelToggle=Widget(map); map.SidePanelToggle:SetSize(32,32)
    function map:IsSidePanelShown() return self.QuestLog:IsShown() end
    function map.SidePanelToggle:Refresh() return self:GetParent():IsSidePanelShown() end
    local coords=Widget(map); coords.PlayerCoords=Widget(coords); coords.CursorCoords=Widget(coords)
    map.overlayFrames={coords}
    TomTomWorldFrame=Widget(map); TomTomWorldFrame:SetAlpha(.8)
    map.NavBar:SetPoint('TOPLEFT',map.TitleCanvasSpacerFrame,'TOPLEFT',64,-25)
    map.QuestLog=Widget(map); map.questLogWidth=333
    map.QuestLog:SetPoint('TOPRIGHT',map,'TOPRIGHT',-3,-25)
    map.QuestLog.QuestsFrame=Widget(map.QuestLog)
    local questScroll=Widget(map.QuestLog.QuestsFrame)
    map.QuestLog.QuestsFrame.ScrollFrame=questScroll
    questScroll.Background=Widget(questScroll)
    questScroll.BorderFrame=Widget(questScroll); questScroll.BorderFrame.Border=Widget(questScroll.BorderFrame)
    map.QuestLog.DetailsFrame=Widget(map.QuestLog.QuestsFrame)
    local details=map.QuestLog.DetailsFrame
    details:SetSize(308,502)
    details.ScrollFrame=Widget(details); details.ScrollFrame:SetHeight(430)
    details.ScrollFrame.Contents=Widget(details.ScrollFrame)
    local body=Widget(details.ScrollFrame.Contents); body.objectType='FontString'; body:SetTextColor(.2,.13,.05,1)
    local title=Widget(details.ScrollFrame.Contents); title.objectType='FontString'; title.fontSize=18; title:SetTextColor(.2,.13,.05,1)
    details.ScrollFrame.Contents.regions={body,title}
    function map:UpdateSpacerFrameAnchoring()
        -- Match the native order: spacer anchors first, then canvas rebuild.
        self.TitleCanvasSpacerFrame:SetPoint('BOTTOMRIGHT',self,'TOPRIGHT',
            self.QuestLog:IsShown() and -336 or -3,-67)
        self.ScrollContainer:OnCanvasSizeChanged()
    end
end
map.maximized=false
map:SetPoint('CENTER',UIParent,'CENTER',0,0)
function map:IsMaximized() return self.maximized end
function map:Maximize() self.maximized=true; if WorldMapTitleButton then WorldMapTitleButton:Hide() end end
function map:Minimize() self.maximized=false; if WorldMapTitleButton then WorldMapTitleButton:Show() end end
function map:GetMapID() return 100 end
local nativeMasks={}
map.maskableTextures=nativeMasks
local mask={}
map.useMask=true
function map:GetUseMaskTexture() return self.useMask end
function map:GetMaskTexture() return mask end
function map:RefreshMaskableTextures() end
function map:AddMaskableTexture() error('addon texture must not enter Blizzard maskableTextures') end
local canvas=Widget(map)
local scroll=Widget(map)
map.ScrollContainer=scroll
if not era then
    scroll:SetPoint('TOPLEFT',map.TitleCanvasSpacerFrame,'BOTTOMLEFT',0,0)
    scroll:SetPoint('BOTTOMLEFT',map,'BOTTOMLEFT',0,2)
end
function map:GetCanvas() return canvas end
function map:GetCanvasContainer() return scroll end
function scroll:GetCurrentLayerIndex()
    -- Mirror Blizzard's dependency so an early call fails as in the report.
    local index=1
    for i,level in ipairs(self.zoomLevels) do
        if (rawget(self,'currentScale') or 1)>=level.scale then index=i end
    end
    return self.zoomLevels[index].layerIndex
end
local nativeZoomBuilds=0
scroll.mapID=1440
function scroll:GetScaleForMaxZoom() return self.zoomLevels[#self.zoomLevels].scale end
function scroll:GetCanvasScale() return rawget(self,'currentScale') or 1 end
function scroll:GetNormalizedHorizontalScroll() return .5 end
function scroll:GetNormalizedVerticalScroll() return .5 end
function scroll:InstantPanAndZoom(scale,x,y)
    assert(not combat or (PatchToolsMaps.pinInputGuard and not self:IsProtected()))
    self.currentScale,self.panX,self.panY=scale,x,y
end
function scroll:OnMouseWheel(delta)
    if rawget(self,'overview') then return end
    self.currentScale=delta>0 and self:GetScaleForMaxZoom() or self.zoomLevels[1].scale
end

function scroll:CreateZoomLevels()
    nativeZoomBuilds=nativeZoomBuilds+1
    self.zoomLevels=setmetatable({{scale=1,layerIndex=1},{scale=2,layerIndex=1}},
        {__newindex=function() error('addon must not mutate Blizzard zoomLevels') end})
end
function scroll:OnCanvasSizeChanged()
    self:CreateZoomLevels(); self:ResetZoom(true)
end
function scroll:ResetZoom(ignoreScaleRatio)
    assert(ignoreScaleRatio==true)
    self.currentScale=self.zoomLevels[1].scale
    self.panX,self.panY=.5,.5
    self.resets=(rawget(self,'resets') or 0)+1
end
-- XML binds the original handler before the addon is loaded. Real wheel
-- input calls the registered script, not a later replacement of the method.
scroll:SetScript('OnMouseWheel',scroll.OnMouseWheel)
local function Wheel(delta)
    if scroll:IsMouseWheelEnabled() then scroll.scripts.OnMouseWheel(scroll,delta) end
end
scroll.GetCursorPosition=false
scroll:CreateZoomLevels()
combat=true
Event('ADDON_LOADED','Blizzard_WorldMap')
assert(not Maps.map,'late map attachment must wait until combat ends')
combat=false
Event('PLAYER_REGEN_ENABLED')
assert(Maps.map==map and Maps.dragBar:IsShown() and Maps.resizeGrip:IsShown())
Maps.db.extendedZoom=true; Maps:Refresh(true)
assert(#scroll.zoomLevels==2 and nativeZoomBuilds==1)
scroll:CreateZoomLevels(); assert(#scroll.zoomLevels==2)
Maps.db.extendedZoom=false; Maps:Refresh(true); assert(#scroll.zoomLevels==2)
-- The extra overlay renderer never changes the explored list.
local overlay={textureWidth=300,textureHeight=200,offsetX=0,offsetY=0,fileDataIDs={111,222}}
explored={overlay}; Maps:RefreshReveal()
explored={}; Maps:RefreshReveal()
assert(#explored==0 and #Maps.textures==2)
assert(Maps.textures[1].alpha==.5 and Maps.textures[2].width==44)
assert(not Maps.textures[1].desaturated and Maps.textures[1].vertexColor[1]==1)
assert(Maps.textures[2].texCoord[2]==44/64)
assert(Maps.textures[1].mask==mask and map.maskableTextures==nativeMasks and next(nativeMasks)==nil)
map.useMask=false; map:RefreshMaskableTextures(); assert(rawget(Maps.textures[1],'mask')==nil)
map.useMask=true; map:RefreshMaskableTextures(); assert(Maps.textures[1].mask==mask)
Maps.db.mode='full'; Maps:RefreshReveal(); assert(Maps.textures[1].alpha==1)
assert(not Maps.textures[1].desaturated and Maps.textures[1].vertexColor[1]==1)
Maps.db.mode='classic'; Maps:RefreshReveal(); assert(not Maps.textures[1]:IsShown())
Maps.db.mode='full'; explored={overlay}; Maps:RefreshReveal(); assert(not Maps.textures[1]:IsShown())
explored={}; artID=56; Maps:RefreshReveal(); assert(not Maps.textures[1]:IsShown())
local invalid={textureWidth=300,textureHeight=200,offsetX=0,offsetY=0,fileDataIDs={111}}
assert(not Maps:ValidateOverlay(invalid,layer))
invalid.fileDataIDs={111,222}; invalid.isShownByMouseOver=true
assert(not Maps:ValidateOverlay(invalid,layer))
invalid.isShownByMouseOver=false; invalid.offsetX=0/0
assert(not Maps:ValidateOverlay(invalid,layer))
local special={textureWidth=300,textureHeight=200,offsetX=0,offsetY=0,fileDataIDs={111,222},isShownByMouseOver=true}
assert(#Maps:PlanOverlays({overlay},{special},layer,'full')==0)
-- Independently generated client data works without a learned exploration cache.
local catalogCount,artCount=0,0
for art,layers in pairs(Maps.catalog[build]) do
    artCount=artCount+1
    for key,overlays in pairs(layers) do
        local index,lw,lh,tw,th=key:match('^(%d+):(%d+):(%d+):(%d+):(%d+)$')
        for _,entry in ipairs(overlays) do
            assert(Maps:ValidateOverlay(entry,{tileWidth=tonumber(tw),tileHeight=tonumber(th)}))
            catalogCount=catalogCount+1
        end
    end
end
assert(artCount==(era and 41 or 45) and catalogCount==(era and 525 or 572))
local oldLayer=layer
layer={layerWidth=1002,layerHeight=668,tileWidth=256,tileHeight=256}
artID=fixtureArt; Maps.db.knownOverlays={}; explored={}; Maps.db.mode='mist'
Maps:RefreshReveal()
assert(Maps.textures[1]:IsShown() and Maps.textures[1].alpha==.5 and #explored==0)
assert(#Maps:GetCatalog(fixtureArt,1,layer)>0)
if not era then assert(#Maps:GetCatalog(fixtureArt,1,layer)==15) end
explored=Maps:GetCatalog(fixtureArt,1,layer); Maps:RefreshReveal()
assert(not Maps.textures[1]:IsShown())
assert(#Maps:GetCatalog(fixtureArt,2,layer)==0)
local savedBuild=GetBuildInfo
if era then
    GetBuildInfo=function() return '1.15.9','70576','',11509 end
    explored={}; Maps.db.knownOverlays={}
    assert(#Maps:GetCatalog(fixtureArt,1,layer)>0,'current Era patch must have its verified catalog')
    for _,mode in ipairs({'classic','mist','full'}) do
        Maps.db.mode=mode; Maps:RefreshReveal()
        if mode=='classic' then assert(not Maps.textures[1]:IsShown())
        else assert(Maps.textures[1]:IsShown() and Maps.textures[1].alpha==(mode=='mist' and .5 or 1)) end
    end
    local id,size=next(Maps.catalogTextureSizes[70576])
    local fw,fh=Maps:TextureSize(id,1,1)
    assert(fw==size[1] and fh==size[2],'current client texture edge dimensions must be preserved')
    Maps.db.mode='mist'
end
if not era then
    GetBuildInfo=function() return '1.60.1','70790','',16001 end
    artID=2152 -- Duskwood / UiMap 1431, from the current client export.
    explored={}; Maps.db.knownOverlays={}
    assert(#Maps:GetCatalog(artID,1,layer)>0,'Forever 70790 needs a verified Duskwood catalog')
    for _,mode in ipairs({'classic','mist','full'}) do
        Maps.db.mode=mode; Maps:RefreshReveal()
        if mode=='classic' then assert(not Maps.textures[1]:IsShown())
        else assert(Maps.textures[1]:IsShown() and Maps.textures[1].alpha==(mode=='mist' and .5 or 1)) end
    end
    local id,size=next(Maps.catalogTextureSizes[70790])
    local fw,fh=Maps:TextureSize(id,1,1)
    assert(fw==size[1] and fh==size[2])
    Maps.db.mode='mist'; artID=fixtureArt
end
if not era then
    GetBuildInfo=function() return '1.60.1','70862','',16001 end
    artID=2167 -- Ashenvale, UiMap 1440 in the verified 70862 export.
    explored={}; Maps.db.knownOverlays={}
    assert(Maps:GetCatalogBuild()==70790,'verified compatible build uses the canonical dataset')
    assert(#Maps:GetCatalog(artID,1,layer)>0)
    for _,mode in ipairs({'classic','mist','full'}) do
        Maps.db.mode=mode; Maps:RefreshReveal()
        if mode=='classic' then assert(not Maps.textures[1]:IsShown())
        else assert(Maps.textures[1]:IsShown() and Maps.textures[1].alpha==(mode=='mist' and .5 or 1)) end
    end
    local id,size=next(Maps.catalogTextureSizes[70790])
    local fw,fh=Maps:TextureSize(id,1,1)
    assert(fw==size[1] and fh==size[2],'compatible build must use the same narrow-texture sizes')
    Maps.db.mode='mist'; artID=fixtureArt
end
if not era then
    for _,verifiedBuild in ipairs({'70888','70938'}) do
    GetBuildInfo=function() return '1.60.1',verifiedBuild,'',16001 end
    artID=2165 -- Westfall in the independently verified client export.
    explored={}; Maps.db.knownOverlays={}; Maps.db.mode='mist'
    assert(Maps:GetCatalogBuild()==70790 and #Maps:GetCatalog(artID,1,layer)==14)
    Maps:RefreshReveal()
    assert(Maps.textures[1]:IsShown() and Maps.textures[1].alpha==.5,
        'Westfall on build 70888 renders missing exploration at half opacity')
    assert(Maps:BuildRevealStatus():find('catalog=14',1,true),'status reports Westfall coverage')
    artID=fixtureArt
    end
end
-- Future client patches retain the last bundled preview, even before a release.
for _,futureBuild in ipairs({'70939','71001','99999'}) do
    GetBuildInfo=function() return era and '1.15.9' or '1.60.1',futureBuild,'',era and 11509 or 16001 end
    local expected=era and 70576 or 70790
    assert(select('#',Maps:GetCatalogBuild())==1 and Maps:GetCatalogBuild()==expected)
    local selected,source=Maps:GetCatalogSelection()
    assert(selected==expected and source=='fallback')
    assert(Maps:BuildRevealStatus():find('catalogSource=fallback',1,true))
    for mapArt,artLayers in pairs(Maps.catalog[expected]) do
        for geometry,entries in pairs(artLayers) do
            local index,lw,lh,tw,th=geometry:match('^(%d+):(%d+):(%d+):(%d+):(%d+)$')
            local shape={layerWidth=tonumber(lw),layerHeight=tonumber(lh),tileWidth=tonumber(tw),tileHeight=tonumber(th)}
            assert(Maps:GetCatalog(mapArt,tonumber(index),shape)==entries,'every bundled map survives a future patch')
        end
    end
    explored={}; Maps.db.knownOverlays={}; artID=fixtureArt
    for _,mode in ipairs({'mist','full','classic'}) do
        Maps.db.mode=mode; Maps:RefreshReveal()
        assert(Maps.textures[1]:IsShown()==(mode~='classic'))
        if mode~='classic' then assert(Maps.textures[1].alpha==(mode=='mist' and .5 or 1)) end
    end
    assert(#Maps:GetCatalog(fixtureArt,2,layer)==0,'different layers cannot reuse mismatched data')
    local changed={layerWidth=1003,layerHeight=668,tileWidth=256,tileHeight=256}
    assert(#Maps:GetCatalog(fixtureArt,1,changed)==0,'changed geometry is isolated to its map')
    assert(#Maps:GetCatalog(-999,1,layer)==0,'unknown art never borrows another map')
    local id,size=next(Maps.catalogTextureSizes[expected])
    local w,h=Maps:TextureSize(id,1,1)
    assert(w==size[1] and h==size[2],'fallback preserves narrow-edge texture dimensions')
    Maps:UpdateOptions()
    assert(Maps.optionsUI.status.text==Maps:T('CATALOG_FALLBACK',futureBuild))
end
-- Even an exact build belonging to the other product must never select its data.
GetBuildInfo=function() return 'test',tostring(era and 70790 or 70576),'',0 end
assert(Maps:GetCatalogBuild()==(era and 70576 or 70790))
local family=Maps.catalogProductBuilds[era and 'era' or 'forever']
local savedCatalogs={}
for _,id in ipairs(family) do savedCatalogs[id]=Maps.catalog[id]; Maps.catalog[id]=nil end
assert(Maps:GetCatalogBuild()==nil and select('#',Maps:GetCatalogBuild())==1)
assert(Maps:BuildRevealStatus():find('catalogBuild=nil',1,true))
Maps:UpdateOptions()
assert(Maps.optionsUI.status.text==Maps:T('CATALOG_MISSING',tostring(era and 70790 or 70576)))
for id,entries in pairs(savedCatalogs) do Maps.catalog[id]=entries end
Maps.db.mode='mist'
GetBuildInfo=savedBuild
Maps:UpdateOptions()
if era then
    local id,size=next(Maps.catalogTextureSizes[70003])
    local fw,fh=Maps:TextureSize(id,1,1)
    assert(fw==size[1] and fh==size[2])
else
    local fw,fh=Maps:TextureSize(8124659,237,9)
    assert(fw==256 and fh==32)
end
if era then assert(not PT.optionPages.phase and not PT.optionNavigation.phase) end
layer=oldLayer; artID=56; explored={}; Maps.db.knownOverlays={}
-- Window scale, reset, fullscreen and combat deferral.
local function WindowFactor() return era and map:GetWidth()/Maps.originalWidth or map:GetScale()/Maps.originalScale end
Maps.windowDB.scale=1.3; Maps:Refresh(); assert(math.abs(WindowFactor()-1.3)<.00001)
map:Maximize(); assert(map.scale==1 and not Maps.dragBar:IsShown())
map:Minimize(); assert(math.abs(WindowFactor()-1.3)<.00001 and Maps.dragBar:IsShown())
map.protected=true; combat=true; Maps.windowDB.scale=.8; Maps:Refresh(); assert(math.abs(WindowFactor()-1.3)<.00001)
Maps.db.extendedZoom=true; Maps:Refresh(true); assert(#scroll.zoomLevels==2)
map.protected=nil; combat=false; Event('PLAYER_REGEN_ENABLED'); assert(math.abs(WindowFactor()-.8)<.00001 and #scroll.zoomLevels==2)
Maps.dragBar.scripts.OnDragStart(); assert(Maps.moving)
Maps.dragBar.scripts.OnDragStop(); assert(not Maps.moving and Maps.windowDB.x and Maps.windowDB.y)
Maps.dragBar.scripts.OnDragStart()
map.protected=true; combat=true; Event('PLAYER_REGEN_DISABLED')
assert(not Maps.moving and not Maps.moveDriver.scripts.OnUpdate)
assert(Maps.dragBar:IsShown() and Maps.resizeGrip:IsShown())
Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
assert(Maps.resizeGrip:IsShown() and not Maps.resizeGrip.scripts.OnUpdate)
map.protected=nil; combat=false; Event('PLAYER_REGEN_ENABLED')
Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
cursorX,cursorY=100000,-100000
Maps.resizeGrip.scripts.OnUpdate(); assert(Maps.windowDB.scale>1.5)
Maps.resizeGrip.scripts.OnMouseUp(); assert(not Maps.resizeGrip.scripts.OnUpdate)
Maps:ResetWindow(); assert(map.scale==1 and Maps.windowDB.x==nil and Maps.windowDB.y==nil)
-- Full reset is wired to the options button, including native view/zoom.
local anchor=Maps.resizeGrip.points[1]
assert(anchor[1]=='BOTTOMRIGHT' and anchor[2]==map and anchor[3]=='BOTTOMRIGHT')
assert(anchor[4]==2 and anchor[5]==-2)
assert(Maps.resizeGrip.width==20 and Maps.resizeGrip.height==20)
if era then assert(Maps.dragBar==WorldMapTitleButton and not Maps.ownsDragBar and nativeDragCalls>0 and Maps.dragBar.scripts.OnUpdate)
else assert(Maps.dragBar.height==19 and #Maps.dragBar.points==2) end
Maps.db.extendedZoom=true; Maps.windowDB.scale=1.4; Maps.windowDB.x=.4; Maps.windowDB.y=.6
Maps:Refresh(true); scroll.currentScale=4; scroll.panX,scroll.panY=.9,.1
Maps.optionsUI.reset.scripts.OnClick()
assert(not map:IsShown() and panelCloses==1)
if era then assert(secureCalls>=2) end
assert(map.scale==1 and Maps.windowDB.x==nil and Maps.windowDB.y==nil and Maps.db.extendedZoom)
if era then assert(#scroll.zoomLevels==2 and scroll.currentScale==1 and scroll.panX==.5 and scroll.panY==.5) end
assert(Maps.optionsUI.checks.extendedZoom.checked==era)
if not era then
    assert(Maps.optionsUI.checks.extendedZoom.enabled==false and Maps.db.extendedZoom,
        'temporary native-only UI preserves saved extended zoom preference')
end
map:Show()
if not era then
    map:UpdateSpacerFrameAnchoring()
    assert(#scroll.zoomLevels==2 and scroll.currentScale==1 and scroll.panX==.5 and scroll.panY==.5,
        'Forever reset is applied by the next native open flow')
end
local resets=scroll.resets
map.protected=true; combat=true; Maps.db.extendedZoom=true; Maps.windowDB.scale=1.2
Maps:ResetMap(); assert(scroll.resets==resets and Maps.resetViewPending and Maps.resetPending)
assert(map:IsShown() and panelCloses==1) -- protected UI close waits for combat to end
map.protected=nil; combat=false; Event('PLAYER_REGEN_ENABLED')
assert(scroll.resets==resets+(era and 1 or 0) and not Maps.resetViewPending and not Maps.resetPending)
assert(not map:IsShown() and panelCloses==2)
map:Show()
map:Maximize(); Maps:ResetMap(); assert(Maps.resetViewPending and Maps.resetPending)
assert(not map:IsShown())
map:Minimize(); map:Show(); assert(not Maps.resetViewPending and not Maps.resetPending)
map:Hide(); local closes=panelCloses
Maps:ResetMap(); assert(Maps.resetViewPending and Maps.zoomPending)
assert(not map:IsShown() and panelCloses==closes)
map:Show(); assert(not Maps.resetViewPending and not Maps.zoomPending)
-- First-open/minimize/scale notifications can precede CreateZoomLevels.
-- Both nil and empty tables must defer native layer queries and view reset.
artID=fixtureArt; layer={layerWidth=1002,layerHeight=668,tileWidth=256,tileHeight=256}
Maps.db.mode='mist'; Maps:RefreshReveal()
assert(Maps.textures[1]:IsShown())
scroll.zoomLevels=nil
Maps:RefreshReveal(); assert(not Maps.textures[1]:IsShown())
map:Minimize(); map:OnCanvasScaleChanged()
Maps:ResetMap(); assert(Maps.resetViewPending and Maps.zoomPending)
assert(not map:IsShown())
scroll.zoomLevels={}
map:Minimize(); map:OnCanvasScaleChanged(); Maps:RefreshReveal()
assert(Maps.resetViewPending and Maps.zoomPending)
scroll:CreateZoomLevels()
map:Show()
assert(Maps.textures[1]:IsShown()) -- reopening rebuilds the native view and overlays
Maps:Refresh()
assert(not Maps.resetViewPending and not Maps.zoomPending and scroll.currentScale==1)
print('PASS: addon absent/late load, API registration, mist default, mode selection, overlay learning/rendering, texture tiling, art isolation, zoom limits, window controls, combat deferral and reset.')

assert(map.clamped==false)
map:Show(); Maps.db.movable=true; Maps.db.resizable=true
Maps.dragBar.scripts.OnDragStart()
cursorX,cursorY=-100000,100000
Maps.moveDriver.scripts.OnUpdate()
assert(Maps.windowDB.x<0 and Maps.windowDB.y>1)
Maps.dragBar.scripts.OnDragStop()
Maps.db.extendedZoom=true; Maps.extraZoomScale=nil; scroll.currentScale=2
local levels=scroll.zoomLevels
if era then
Wheel(1)
assert(scroll.currentScale==2.5 and Maps.extraZoomScale==2.5)
Wheel(1); assert(scroll.currentScale==3.125)
Wheel(-1); assert(scroll.currentScale==2.5)
Wheel(-1); assert(scroll.currentScale==2 and Maps.extraZoomScale==2)
for i=1,20 do Wheel(1) end
assert(scroll.currentScale==8 and scroll.zoomLevels==levels and #levels==2)

else
    Wheel(1); assert(scroll.currentScale==2 and not Maps.extraZoomScale)
    Wheel(-1); assert(scroll.currentScale==1 and Maps.zoomDiagnostics.reason=='native-only')
    assert(scroll.zoomLevels==levels)
end

do
    assert(Maps.db.rememberZoom==true)
    Maps.db.rememberZoom=true
    local oldGuard=Maps.pinInputGuard
    if not era then Maps.pinInputGuard={} end
    scroll.currentScale=2; Maps:ClearExtraZoom()
    Wheel(1)
    do
        -- Blizzard resets the viewport to the native minimum before the
        -- addon wheel hook. A single step back must keep the northern edge.
        local oldH,oldV=scroll.GetNormalizedHorizontalScroll,scroll.GetNormalizedVerticalScroll
        local oldZoom,oldCursor=scroll.InstantPanAndZoom,scroll.GetCursorPosition
        local oldX,oldY,oldTarget,oldDirty=scroll.GetCurrentScrollX,scroll.GetCurrentScrollY,scroll.SetPanTarget,scroll.MarkCanvasDirty
        local x,y=.63,.2
        scroll.GetNormalizedHorizontalScroll=function() return x end
        scroll.GetNormalizedVerticalScroll=function() return y end
        scroll.GetCurrentScrollX,scroll.GetCurrentScrollY=scroll.GetNormalizedHorizontalScroll,scroll.GetNormalizedVerticalScroll
        local child,normH,normV=rawget(scroll,'Child'),rawget(scroll,'NormalizeHorizontalSize'),rawget(scroll,'NormalizeVerticalSize')
        scroll.Child={GetLeft=function() return 0 end,GetTop=function() return 1 end}
        scroll.GetCursorPosition=function() return .6,.9 end
        scroll.NormalizeHorizontalSize=function(_,v) return v end
        scroll.NormalizeVerticalSize=scroll.NormalizeHorizontalSize
        scroll.MarkCanvasDirty=function() end
        scroll.SetPanTarget=function(_,a,b) x,y=a,b end
        scroll.InstantPanAndZoom=function(self,z,a,b,skip)
            local ratio=(era or not skip) and self.currentScale/z or 0
            x=a+(x-a)*ratio
            y=math.max(.5/z,b+(y-b)*ratio)
            self.currentScale=z
        end
        scroll.scripts.OnMouseUp(scroll,"LeftButton")
        x,y=.5,.5
        Wheel(-1)
        assert(scroll.currentScale==2 and math.abs(x-.62)<.00001 and math.abs(y-.25)<.00001)
        scroll.Child,scroll.NormalizeHorizontalSize,scroll.NormalizeVerticalSize=child,normH,normV
        scroll.GetNormalizedHorizontalScroll,scroll.GetNormalizedVerticalScroll=oldH,oldV
        scroll.InstantPanAndZoom,scroll.GetCursorPosition=oldZoom,oldCursor
        scroll.GetCurrentScrollX,scroll.GetCurrentScrollY,scroll.SetPanTarget,scroll.MarkCanvasDirty=oldX,oldY,oldTarget,oldDirty
        Wheel(1)
    end
    local ratio=Maps.windowDB.zoomByMap[map:GetMapID()]
    assert(ratio==2.5)
    do
        local h,v=scroll.GetNormalizedHorizontalScroll,scroll.GetNormalizedVerticalScroll
        scroll.GetNormalizedHorizontalScroll=function(s) return s.panX end
        scroll.GetNormalizedVerticalScroll=function(s) return s.panY end
        for _,scale in ipairs({1,2.5}) do
            scroll.panX,scroll.panY=.249,.663
            map:Hide()
            scroll.currentScale,scroll.panX,scroll.panY=scale,.5,.5
            map:Show()
            assert(scroll.currentScale==2.5 and scroll.panX==.249 and scroll.panY==.663)
        end
        scroll.GetNormalizedHorizontalScroll,scroll.GetNormalizedVerticalScroll=h,v
    end
    map:Hide(); scroll.currentScale=1; map:Show()
    assert(scroll.currentScale==2.5)
    do
        local original=map.GetMapID
        scroll.scripts.OnMouseDown(scroll,"RightButton")
        map.GetMapID=function() return 1415 end
        Maps.windowDB.zoomByMap[1415]=2
        map:OnMapChanged()
        scroll.scripts.OnMouseUp(scroll,"RightButton")
        assert(scroll.currentScale==1 and scroll.panX==.5 and scroll.panY==.5)
        assert(Maps.windowDB.zoomByMap[1415]==2)
        map:OnMapChanged()
        assert(scroll.currentScale==1)
        map:Hide(); map:Show()
        assert(scroll.currentScale==2)
        map.GetMapID=original
        map:OnMapChanged()
        assert(scroll.currentScale==1)
        local set,best,pending,follow=map.SetMapID,C_Map.GetBestMapForUnit,Maps.zoneFollowPending,Maps.db.followPlayerZone
        Maps.db.followPlayerZone=true
        map.GetMapID=original
        Maps.zoneFollowPending={from=map:GetMapID()}
        C_Map.GetBestMapForUnit=function() return 1415 end
        map.SetMapID=function(_,id)
            map.GetMapID=function() return id end
            scroll.currentScale=1.5
            map:OnMapChanged()
        end
        scroll.currentScale=1
        Maps:FlushZoneFollow()
        assert(scroll.currentScale==1 and Maps.windowDB.zoomByMap[1415]==2)
        map.SetMapID,C_Map.GetBestMapForUnit,Maps.zoneFollowPending,Maps.db.followPlayerZone=set,best,pending,follow
        Maps.windowDB.zoomByMap[1415]=nil
        map.GetMapID=original
    end
    combat=true
    map:Hide(); scroll.currentScale=1; map:Show()
    assert(scroll.currentScale==1 and Maps.windowDB.zoomByMap[map:GetMapID()]==ratio)
    combat=false
    Maps.db.extendedZoom=false
    Maps:QueueRememberedZoom()
    assert(scroll.currentScale==2)
    Maps.db.extendedZoom=true
    local previousBest,previousPosition=C_Map.GetBestMapForUnit,C_Map.GetPlayerMapPosition
    local prevPan=scroll.SetPanTarget
    local playerX,calls=.6,0
    C_Map.GetBestMapForUnit=function() return map:GetMapID() end
    C_Map.GetPlayerMapPosition=function() return {GetXY=function() return playerX,.4 end} end
    scroll.SetPanTarget=function(_,x,y) assert(x==playerX and y==.4); calls=calls+1 end
    Maps.db.centerOnZoom=true
    Wheel(1); assert(scroll.panX==playerX and scroll.panY==.4)
    Maps.db.followPlayer=true
    local function Tick() Maps.playerPanDriver.scripts.OnUpdate(nil,.2) end
    Tick(); Tick(); assert(calls==1)
    playerX=.65; Tick(); assert(calls==2)
    scroll.scripts.OnMouseDown(scroll,"LeftButton"); scroll.scripts.OnMouseUp(scroll,"LeftButton")
    assert(not Maps.followPaused)
    scroll.scripts.OnMouseDown(scroll,"LeftButton"); cursorX=cursorX+12
    scroll.scripts.OnMouseUp(scroll,"LeftButton"); playerX=.7; Tick(); assert(Maps.followPaused and calls==2)
    map:Hide(); map:Show(); Tick(); assert(not Maps.followPaused and calls==3)
    combat=true; playerX=.8; Tick(); assert(calls==3); combat=false
    C_Map.GetBestMapForUnit=function() return -1 end
    Tick(); assert(calls==3)
    C_Map.GetBestMapForUnit,C_Map.GetPlayerMapPosition=previousBest,previousPosition
    scroll.SetPanTarget=prevPan
    Maps.db.followPlayer,Maps.db.centerOnZoom=false,false
    Maps.pinInputGuard=oldGuard
    Maps.db.rememberZoom=false; Maps:ClearExtraZoom()
end

scroll.currentScale=2
map.protected=true; combat=true; local secureBefore=secureCalls
Wheel(1); assert(secureCalls==secureBefore and scroll.currentScale==2)
SlashCmdList.PATCHTOOLSMAPS('reset')
assert(Maps.resetPending and map:IsShown())
map.protected=nil; combat=false; Event('PLAYER_REGEN_ENABLED')
assert(not map:IsShown() and Maps.windowDB.scale==1 and not Maps.windowDB.x and not Maps.windowDB.y)
map:Show(); Maps.windowDB.scale=5; Maps.windowDB.x=-2; Maps.windowDB.y=3; Maps:ApplyWindow()
SlashCmdList.PATCHTOOLSMAPS('reset')
assert(not map:IsShown() and Maps.windowDB.scale==1 and not Maps.windowDB.x and not Maps.windowDB.y)
-- World/continent overviews may have exactly one native scale and no
-- native wheel zoom. The addon must receive the actual registered event.
for _,overview in ipairs({'world','continent'}) do
    scroll.overview=overview
    scroll.zoomLevels=setmetatable({{scale=.75,layerIndex=1}},
        {__newindex=function() error('native overview zoom levels must remain untouched') end})
    scroll.currentScale=.75; Maps.extraZoomScale=nil; Maps.db.extendedZoom=true
    if era then
    Wheel(1); assert(scroll.currentScale==.9375)
    Wheel(1); assert(scroll.currentScale==1.171875)
    Wheel(-1); Wheel(-1); assert(scroll.currentScale==.75 and not Maps.extraZoomScale)
    local original=scroll.zoomLevels
    for i=1,20 do Wheel(1) end
    assert(scroll.currentScale==3 and scroll.zoomLevels==original and #original==1)
    else
        Wheel(1); Wheel(-1)
        assert(scroll.currentScale==.75 and not Maps.extraZoomScale)
    end
    scroll.scripts.OnMouseUp(scroll,'RightButton'); assert(not Maps.extraZoomScale)
    Maps.db.extendedZoom=false; scroll.currentScale=.75
    Wheel(1); assert(scroll.currentScale==.75)
    Maps.db.extendedZoom=true; map.protected=true; combat=true
    Wheel(1); assert(scroll.currentScale==.75)
    map.protected=nil; combat=false
end
scroll.overview=nil; scroll.zoomLevels=levels
assert(scroll:IsMouseWheelEnabled() and Maps.zoomDiagnostics.calls>0)
SlashCmdList.PATCHTOOLSMAPS('status')
assert(Maps:BuildZoomStatus():find('Wheel events=',1,true))
do
    local api,open=PT.copyReportAPI,PT.OpenDebugReport
    local copied
    PT.copyReportAPI=1; PT.OpenDebugReport=function(_,text) copied=text end
    SlashCmdList.PATCHTOOLSMAPS('status')
    assert(type(copied)=='string' and copied:find('Wheel events=',1,true)
        and copied:find('Native method barrier=',1,true),'status opens the complete copyable text')
    SlashCmdList.PATCHTOOLSMAPS('trace')
    assert(copied==Maps:BuildScrollSecurityOrigin(),'trace uses the same copy window')
    assert(PT.diagnosticProviders.PatchToolsMaps():find('Wheel events=',1,true),
        'main report includes Maps diagnostics')
    PT.copyReportAPI,PT.OpenDebugReport=api,open
end
local debugCalls=0
PT.OpenDebugReport=function() debugCalls=debugCalls+1 end
SlashCmdList.PATCHTOOLSMAPS(' debug '); assert(debugCalls==1)
PT.OpenDebugReport=nil; SlashCmdList.PATCHTOOLSMAPS('debug')
assert(PT.lastMessage:find('PatchTools',1,true))

print('PASS: XML-bound hardware wheel events drive zone, world and continent zoom; one-level native tables stay untouched.')
print('PASS: extra wheel zoom without native zoom table mutation, native Era title reuse, unlimited resizing/off-screen dragging and slash reset with combat deferral.')
if era then
    local point=WorldMapScreenAnchor.points[1]
    assert(point[1]=='TOPLEFT' and point[4]==16 and point[5]==-104)
end
-- Reproduce the live report: four native levels exist, wheel events arrive,
-- but the displayed scale remains below their maximum. Extra zoom must not
-- wait for the native handler to reach that maximum before doing anything.
scroll.overview='reported-stalled-native'
scroll.zoomLevels={
    {scale=.57842313536926,layerIndex=1}, {scale=.8,layerIndex=1},
    {scale=1,layerIndex=1}, {scale=1.2387226156132,layerIndex=1},
}
scroll.currentScale=.57842313536926
Maps.extraZoomScale=nil; Maps.db.extendedZoom=true
if era then
Wheel(1)
assert(scroll.currentScale>.57842313536926,'enabled zoom must advance below the native maximum')
local first=scroll.currentScale
Wheel(1); assert(scroll.currentScale>first)
Wheel(-1); assert(math.abs(scroll.currentScale-first)<.00001)
for i=1,20 do Wheel(-1) end
assert(math.abs(scroll.currentScale-.57842313536926)<.00001)
else
    Wheel(1); assert(scroll.currentScale==.57842313536926 and not Maps.extraZoomScale)
end
scroll.overview=nil
print('PASS: live-reported four-level map zoom advances from minimum even when native wheel zoom is stalled.')
-- Reopening with an off-screen saved position must not sanitize it back on-screen.
Maps.initialized=false
Maps.windowDB.scale=5; Maps.windowDB.x=-2; Maps.windowDB.y=3
Maps:Initialize()
assert(Maps.windowDB.scale==5 and Maps.windowDB.x==-2 and Maps.windowDB.y==3)

Maps.initialized=false; Maps.db.extendedZoom=false; Maps:Initialize()
assert(Maps.db.extendedZoom==false,"preserve explicit saved zoom preference")
-- Reinitialization above deliberately reused a registered page; resume the live event fixture.
Maps.initialized=true

-- Regression: Era's native hit test reads physical cursor coordinates. Scaling
-- the entire frame shifts continent selection; growing its dimensions must not.
if era then
    map.protected=nil; combat=false; map.maximized=false; map:Show()
    local cursorMethod=scroll.GetCursorPosition
    local function NativeEraHitTest(px,py,canvasScale,left,top,width,height)
        return (px/canvasScale-left)/width,(top-py/canvasScale)/height
    end
    for _,factor in ipairs({.6,1,1.3,2,5}) do
        Maps.windowDB.scale=factor; Maps:ApplyWindow()
        assert(map:GetEffectiveScale()==Maps.originalScale)
        assert(math.abs(map:GetWidth()-Maps.originalWidth*factor)<.00001)
        for _,canvasScale in ipairs({.75,1,2,4}) do
            for _,point in ipairs({{.22,.4},{.75,.52}}) do
                local left,top,width,height=90,850,1000,668
                local px=(left+point[1]*width)*canvasScale*map:GetEffectiveScale()
                local py=(top-point[2]*height)*canvasScale*map:GetEffectiveScale()
                local hx,hy=NativeEraHitTest(px,py,canvasScale,left,top,width,height)
                assert(math.abs(hx-point[1])<.00001 and math.abs(hy-point[2])<.00001,
                    'visible continent and native click position must agree after resize')
            end
        end
        assert(scroll.GetCursorPosition==cursorMethod,'never replace protected native cursor methods')
    end
    Maps:ResetMap()
    assert(map:GetWidth()==Maps.originalWidth and map:GetHeight()==Maps.originalHeight)
end

if era then
    -- Native viewport rebuilds recreate the fit zoom. Keep relative zoom while
    -- resizing, and avoid resetting it again on ordinary settings refreshes.
    map.protected=nil; combat=false; map.maximized=false; map:Show()
    local rebuilds=0
    function map:OnFrameSizeChanged()
        rebuilds=rebuilds+1
        local fit=self:GetWidth()/Maps.originalWidth
        scroll.zoomLevels={{scale=fit,layerIndex=1},{scale=2*fit,layerIndex=1}}
        scroll.currentScale=fit
    end
    Maps.windowDB.scale=1; Maps:ApplyWindow()
    scroll.zoomLevels={{scale=1,layerIndex=1},{scale=2,layerIndex=1}}
    scroll.currentScale=3
    Maps.db.extendedZoom=true; Maps.windowDB.scale=2; Maps:ApplyWindow()
    assert(rebuilds==1 and scroll.currentScale==6 and Maps.extraZoomScale==6)
    Maps:ApplyWindow(); assert(rebuilds==1,'unchanged dimensions must not rebuild/reset zoom')
    map.protected=true; combat=true; Maps.windowDB.scale=3; Maps:ApplyWindow()
    assert(rebuilds==1 and map:GetWidth()==2*Maps.originalWidth)
    map.protected=nil; combat=false; Maps:Refresh()
    assert(rebuilds==2 and scroll.currentScale==9)
    Maps:ResetMap(); assert(map:GetWidth()==Maps.originalWidth)
end

if era then
    map.protected=nil; combat=false; map.maximized=false; map:Show()
    for _,factor in ipairs({.6,1,1.3,2,5}) do
        Maps.windowDB.scale=factor; Maps:ApplyWindow()
        assert(map:GetScale()==Maps.originalScale,'canvas coordinate scale must stay native')
        assert(map.MiniBorderFrame:GetScale()==factor,'fixed native border artwork must grow with the viewport')
        assert(WorldMapTitleButton:GetScale()==factor and WorldMapFrameCloseButton:GetScale()==factor)
        assert(map.MaximizeMinimizeFrame:GetScale()==factor)
        local topLeft,bottomRight=scroll.points[1],scroll.points[2]
        assert(topLeft[1]=='TOPLEFT' and topLeft[2]==map and topLeft[4]==20*factor and topLeft[5]==-22*factor)
        assert(bottomRight[1]=='BOTTOMRIGHT' and bottomRight[2]==map and bottomRight[4]==-10*factor and bottomRight[5]==28*factor)
        -- XML-fixed border and title sizes now retain their original proportions.
        assert(MiniBorderLeft:GetWidth()*map.MiniBorderFrame:GetScale()==512*factor)
        assert(MiniBorderRight:GetWidth()*map.MiniBorderFrame:GetScale()==128*factor)
        assert(WorldMapTitleButton:GetWidth()*WorldMapTitleButton:GetScale()==544*factor)
    end
    map:Maximize()
    assert(map.MiniBorderFrame:GetScale()==1 and WorldMapFrameCloseButton:GetScale()==1)
    assert(scroll.points[1][4]==11 and scroll.points[1][5]==-70 and scroll.points[2][5]==28)
    map:Minimize(); assert(map.MiniBorderFrame:GetScale()==Maps.windowDB.scale)
    map.protected=true; combat=true; local before=map.MiniBorderFrame:GetScale()
    Maps.windowDB.scale=1.7; Maps:ApplyWindow(); assert(map.MiniBorderFrame:GetScale()==before)
    map.protected=nil; combat=false; Maps:Refresh(); assert(map.MiniBorderFrame:GetScale()==1.7)
    Maps:ResetMap(); assert(map.MiniBorderFrame:GetScale()==1 and WorldMapFrameCloseButton:GetScale()==1)
    assert(scroll.points[1][4]==20 and scroll.points[2][5]==28)
end

if era then
    -- Resize a zoomed/panned canvas using Era's native pan interpolation and
    -- viewport-dependent scroll getters. Neither repeated resets nor focus
    -- drift may be hidden by the simpler InstantPanAndZoom fixture above.
    map.protected=nil; combat=false; map.maximized=false; Maps.windowDB.scale=1; map:Show(); Maps:ApplyWindow()
    local fullRebuilds,fitUpdates=0,0
    local offsetX,offsetY=0,0
    local canvasWidth,canvasHeight=1000,700
    local function ViewportWidth()
        return map:GetWidth()+scroll.points[2][4]-scroll.points[1][4]
    end
    local function ViewportHeight()
        return map:GetHeight()+scroll.points[1][5]-scroll.points[2][5]
    end
    function scroll:GetNormalizedHorizontalScroll()
        return (2*offsetX*self.currentScale+ViewportWidth())/(2*canvasWidth*self.currentScale)
    end
    function scroll:GetNormalizedVerticalScroll()
        return (2*offsetY*self.currentScale+ViewportHeight())/(2*canvasHeight*self.currentScale)
    end
    function scroll:CreateZoomLevels()
        fitUpdates=fitUpdates+1
        local fit=math.min(ViewportWidth()/canvasWidth,ViewportHeight()/canvasHeight)
        self.zoomLevels={{scale=fit,layerIndex=1},{scale=fit*2,layerIndex=1}}
    end
    function scroll:CalculateScrollExtentsAtScale(scale)
        local x,y=ViewportWidth()/(2*canvasWidth*scale),ViewportHeight()/(2*canvasHeight*scale)
        return x,1-x,y,1-y
    end
    function scroll:GetCurrentScrollX() return rawget(self,"panX") or rawget(self,"targetX") end
    function scroll:GetCurrentScrollY() return rawget(self,"panY") or rawget(self,"targetY") end
    function scroll:SetPanTarget(x,y) self.targetX,self.targetY=x,y end
    function scroll:MarkCanvasDirty()
        if self.panX==self.targetX then self.panX=nil end
        if self.panY==self.targetY then self.panY=nil end
    end
    function scroll:InstantPanAndZoom(scale,x,y)
        assert(not combat or not map:IsProtected())
        local ratio=self:GetCanvasScale()/scale
        x=x+((self:GetCurrentScrollX() or .5)-x)*ratio
        y=y+((self:GetCurrentScrollY() or .5)-y)*ratio
        local xmin,xmax,ymin,ymax=self:CalculateScrollExtentsAtScale(scale)
        local function NativeClamp(value,low,high)
            if value>high then return high elseif value<low then return low end
            return value
        end
        x,y=NativeClamp(x,xmin,xmax),NativeClamp(y,ymin,ymax)
        self.targetX,self.targetY=x,y
        self.currentScale,self.panX,self.panY=scale,x,y
        offsetX=x*canvasWidth-ViewportWidth()/(2*scale)
        offsetY=y*canvasHeight-ViewportHeight()/(2*scale)
    end
    function map:OnFrameSizeChanged()
        fullRebuilds=fullRebuilds+1
        scroll:CreateZoomLevels()
        scroll.currentScale=scroll.zoomLevels[1].scale
        scroll.panX,scroll.panY=.5,.5
    end
    scroll:CreateZoomLevels()
    scroll.currentScale=scroll.zoomLevels[1].scale*3
    scroll.panX,scroll.panY=.73,.32
    offsetX=.73*1000-ViewportWidth()/(2*scroll.currentScale)
    offsetY=.32*700-ViewportHeight()/(2*scroll.currentScale)
    local held=true
    function IsMouseButtonDown(button) assert(button=='LeftButton'); return held end
    cursorX,cursorY=200,200
    Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
    assert(Maps.resizing and Maps.resizeView)
    for i=1,12 do
        cursorX,cursorY=200+i*30,200-i*20
        Maps.resizeGrip.scripts.OnUpdate()
        assert(fullRebuilds==0,'resize must not reset canvas/providers on each mouse move')
        assert(math.abs(scroll.currentScale/scroll.zoomLevels[1].scale-3)<.000001)
        assert(math.abs(scroll:GetNormalizedHorizontalScroll()-.73)<.000001)
        assert(math.abs(scroll:GetNormalizedVerticalScroll()-.32)<.000001)
    end
    assert(Maps.viewportRebuildPending and fitUpdates==13)
    held=false; Maps.resizeGrip.scripts.OnUpdate() -- release outside the grip

    assert(not Maps.resizing and not Maps.resizeView and not Maps.viewportRebuildPending)
    assert(fitUpdates==14 and fullRebuilds==0)
    assert(math.abs(scroll.panX-.73)<.000001 and math.abs(scroll.panY-.32)<.000001,
        'releasing the corner must not recenter the zoomed view')
    Maps.resizeGrip.scripts.OnMouseUp(); assert(fitUpdates==14)
    held=true
    Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
    cursorX,cursorY=cursorX+50,cursorY-30; Maps.resizeGrip.scripts.OnUpdate()
    map.protected=true; combat=true; local before=fitUpdates; Maps:FinishResize()
    assert(not Maps.resizing and fitUpdates==before and Maps.viewportRebuildPending)
    map.protected=nil; combat=false; Maps:Refresh(); assert(not Maps.viewportRebuildPending and fitUpdates==before+1)

    -- At fit zoom the letterboxed axis has inverted native scroll bounds.
    -- Native Clamp branches (rather than sorting these bounds): repeated calls
    -- used to alternate between the opposite edges when shrinking the window.
    for _,dimensions in ipairs({{1000,700},{1000,600},{1000,668}}) do
        canvasWidth,canvasHeight=dimensions[1],dimensions[2]
        scroll:CreateZoomLevels()
        scroll.currentScale=scroll.zoomLevels[1].scale
        scroll.panX,scroll.panY=.5,.5
        scroll:InstantPanAndZoom(scroll.currentScale,.5,.5)
        cursorX,cursorY=500,500; held=true
        Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
        for _,delta in ipairs({-20,-40,-60,-80,-100,-80,-60,-40,0,30,60}) do
            cursorX,cursorY=500+delta,500-delta
            Maps.resizeGrip.scripts.OnUpdate()
            local xmin,xmax,ymin,ymax=scroll:CalculateScrollExtentsAtScale(scroll.currentScale)
            assert(xmin>xmax or ymin>ymax,'fixture must exercise a letterboxed fit axis')
            local expectedX=xmin>xmax+.0000001 and xmax or .5
            local expectedY=ymin>ymax+.0000001 and ymax or .5
            assert(math.abs(scroll.panX-expectedX)<.000001 and math.abs(scroll.panY-expectedY)<.000001,
                'fully zoomed out resize must keep the same native edge, without alternating')
        end
        held=false; Maps.resizeGrip.scripts.OnUpdate()
        -- Native full-step wheel handling does nothing when already at fit.
        -- Our post-hook must likewise leave both scale and pan untouched.
        scroll.overview='native-minimum-noop'
        Maps.extraZoomScale=nil; Maps.db.extendedZoom=true
        local beforeX,beforeY=scroll.panX,scroll.panY
        local beforeScale=scroll.currentScale
        for i=1,20 do
            Wheel(-1)
            assert(scroll.currentScale==beforeScale and scroll.panX==beforeX and scroll.panY==beforeY,
                'scrolling outward at minimum must not reapply native pan/clamp')
        end
        Wheel(1); assert(scroll.currentScale>beforeScale,'zoom in must still work after hitting minimum')
        scroll.overview=nil
    end
    print('PASS: outward wheel events at fit zoom do not move the canvas; zoom in remains available.')
    print('PASS: fully zoomed out resize remains stable with native inverted extents and Clamp branches.')
end

-- Alpha chrome: original button handlers/visibility survive docking, library
-- relayouts and disabling; protected frames and combat mutations are rejected.
if era then
    combat=false; map.maximized=false; Maps.windowDB.scale=1; map:Show()
    C_Map.GetMapInfo=function(id) return {name='Test zone',mapID=id} end
    C_Map.GetBestMapForUnit=function() return 1453 end
    C_Map.GetPlayerMapPosition=function() return {GetXY=function() return .42,.61 end} end
    local questie=Widget(scroll); questie.name='Krowi_WorldMapButtons1'; questie:SetSize(36,36)
    questie:SetPoint('TOPRIGHT',map,'TOPRIGHT',-4,-2)
    local hidden=Widget(scroll); hidden.name='Krowi_WorldMapButtons2'; hidden:SetSize(36,36); hidden:Hide()
    local silver=Widget(map); silver:SetSize(20,20)
    local native=Widget(map); native.name='BlizzardTrackingButton'
    local clicks=0
    questie:SetScript('OnClick',function() clicks=clicks+1 end)
    local handler=questie.scripts.OnClick
    local library={Buttons={questie,hidden,native},SetPoints=function() questie:ClearAllPoints(); questie:SetPoint('TOPRIGHT',map,'TOPRIGHT',-4,-2) end}
    LibStub=function(name)
        if name=='Krowi_WorldMapButtons-1.4' then return library end
        if name=='AceAddon-3.0' then return {GetAddon=function(_,addon)
            if addon~='SilverDragon' then return nil end
            return {GetModule=function(_,module) assert(module=='LDB'); return {worldmap=silver} end}
        end} end
    end
    Maps.db.customFrame=true; Maps:Refresh()
    assert(Maps.customFrame:IsShown() and map:GetScale()==Maps.originalScale)
    assert(scroll.points[1][4]==4 and scroll.points[1][5]==-36 and scroll.points[2][5]==24)
    assert(questie:GetParent()==Maps.customFrame.buttons and silver:GetParent()==Maps.customFrame.buttons)
    assert(hidden:GetParent()==Maps.customFrame.buttons and not hidden:IsShown(),'respect addon visibility preferences')
    assert(native:GetParent()==map,'do not adopt native overlay buttons')
    assert(questie:GetHeight()*questie:GetScale()==24,'toolbar icons should fit a single compact header')
    assert(Maps.customFrame.footer:GetHeight()==14,'empty info slots must not reserve a second footer row')
    for _,factor in ipairs({.6,1,1.6,3}) do
        Maps.windowDB.scale=factor; Maps:ApplyWindow()
        local width=map:GetWidth()+scroll.points[2][4]-scroll.points[1][4]
        local height=map:GetHeight()+scroll.points[1][5]-scroll.points[2][5]
        assert(math.abs(width/height-layer.layerWidth/layer.layerHeight)<.000001,
            'viewport must fit the map art without a blank side panel at any window size')
        assert(math.abs(map:GetHeight()-height-60)<.000001,'chrome overhead stays at 60 pixels')
    end
    Maps.windowDB.scale=1; Maps:ApplyWindow()
    local originalArtWidth,originalArtHeight=layer.layerWidth,layer.layerHeight
    for _,dimensions in ipairs({{512,512},{1002,668},{512,256}}) do
        layer.layerWidth,layer.layerHeight=dimensions[1],dimensions[2]
        map:OnMapChanged()
        local width=map:GetWidth()-8
        local height=map:GetHeight()-60
        assert(math.abs(width/height-dimensions[1]/dimensions[2])<.000001,
            'changing maps must refit the compact window to the new map art')
    end
    layer.layerWidth,layer.layerHeight=originalArtWidth,originalArtHeight
    Maps:Refresh()
    assert(questie.scripts.OnClick==handler); questie.scripts.OnClick(); assert(clicks==1)
    library.SetPoints(); assert(questie.points[1][2]==Maps.customFrame.buttons,'library relayout must return to dock')
    -- Deferred addon initialization must be handled even if the map stays
    -- closed until combat. LibStub upgrades replace functions on the same table.
    map:Hide()
    local late
    library.Buttons=nil
    library.Add=function(self)
        late=Widget(scroll); late.name='Krowi_WorldMapButtons4'; late:SetSize(36,36)
        late:SetPoint('TOPRIGHT',scroll,'TOPRIGHT',-100,-2)
        self.Buttons={questie,hidden,native,late}
        return late
    end
    library.SetPoints=function()
        for _,button in ipairs(library.Buttons or {}) do
            button:ClearAllPoints(); button:SetPoint('TOPRIGHT',scroll,'TOPRIGHT',-100,-2)
        end
    end
    Event('PLAYER_LOGIN')
    assert(library:Add()==late,'observing button creation must preserve its return value')
    assert(late:GetParent()==Maps.customFrame.buttons,'late buttons must dock before the map is opened')
    local hooked=library.SetPoints
    Maps:DiscoverFrameWidgets(); assert(library.SetPoints==hooked,'do not install the same hook repeatedly')
    combat=true; map:Show(); library.SetPoints()
    assert(late.points[1][2]==Maps.customFrame.buttons and questie.points[1][2]==Maps.customFrame.buttons,
        'replacement library relayout must preserve all docked buttons on first combat opening')
    combat=false
    Maps:UpdateFrameCoordinates(); assert(Maps.customFrame.coordinates:GetText():find('42.0, 61.0',1,true))
    do
        local getID,oldMouse,oldCursor=map.GetMapID,scroll.IsMouseOver,scroll.GetNormalizedCursorPosition
        local oldInfo,oldLevels=C_Map.GetMapInfoAtPosition,C_Map.GetMapLevels
        local target,zone,inside,calls=1415,1436,true,0
        map.GetMapID=function() return target end
        scroll.IsMouseOver=function() return inside end
        scroll.GetNormalizedCursorPosition=function() return .4,.7 end
        C_Map.GetMapInfoAtPosition=function(id,x,y)
            assert(id==target and x==.4 and y==.7)
            if zone then return {mapID=zone} end
        end
        C_Map.GetMapLevels=function(id)
            calls=calls+1
            if id==1436 then return 11,21 end
            return 0,0
        end
        local function Hover()
            Maps:UpdateZoneHover()
            local label=Maps.zoneHover.label
            return label:IsShown() and label:GetText() or ""
        end
        assert(Hover():find("11–21",1,true) and Hover():find("11–21",1,true) and calls==1)
        inside=false; assert(Hover()=="")
        inside=true; zone=1453; assert(Hover()=="")
        zone=nil; assert(Hover()=="")
        target=1414; zone=1412; assert(Hover():find("1–12",1,true))
        zone=2665; assert((Hover()~="")==not era)
        zone=1426; assert(Hover():find(era and "1–12" or "1–13",1,true))
        target=1436; assert(Hover()=="")
        local width=Maps.customHeader.width
        Maps.customHeader.width=500
        Maps:UpdateFrameCoordinates()
        assert(Maps.customFrame.title:GetText():find("11–21",1,true))
        Maps.customHeader.width=30
        Maps:UpdateFrameCoordinates()
        assert(Maps.customFrame.title:GetText()==C_Map.GetMapInfo(target).name)
        Maps.customHeader.width=width
        map.GetMapID,scroll.IsMouseOver,scroll.GetNormalizedCursorPosition=getID,oldMouse,oldCursor
        C_Map.GetMapInfoAtPosition,C_Map.GetMapLevels=oldInfo,oldLevels
        Maps:UpdateFrameCoordinates()
    end
    local protected=Widget(map); protected.protected=true
    assert(not Maps:RegisterFrameWidget('protected',protected,'buttons'))
    assert(not Maps:RegisterFrameWidget('invalid',questie,'invalid'))
    assert(not Maps:RegisterFrameWidget('duplicate',questie,'buttons'))
    local info=Widget(map); info:SetPoint('CENTER',map,'CENTER',0,0)
    assert(Maps:RegisterFrameWidget('Timer test',info,'info-right'))
    Maps:LayoutCustomFrame(); assert(info:GetParent()==Maps.customFrame.footer)
    local mapWidth,mapHeight=map:GetSize()
    local mapProtected=rawget(map,'protected')
    map.protected=true; combat=true
    library.SetPoints()
    assert(questie:GetParent()==Maps.customFrame.buttons and questie.points[1][1]=='TOPLEFT'
        and questie.points[1][2]==Maps.customFrame.buttons,'combat library relayout returns to the existing dock')
    scroll:ClearAllPoints()
    scroll:SetPoint('TOPLEFT',map,'TOPLEFT',20,-22)
    scroll:SetPoint('BOTTOMRIGHT',map,'BOTTOMRIGHT',-10,28)
    Maps:Refresh()
    assert(scroll.points[1][4]==4 and scroll.points[1][5]==-36 and scroll.points[2][5]==24,
        'combat refresh restores the cached viewport inset without resizing the protected map')
    assert(map:GetWidth()==mapWidth and map:GetHeight()==mapHeight)
    questie.protected=true
    questie.points={{'TOPRIGHT',map,'TOPRIGHT',-4,-2}}
    Maps:RestoreCombatFrame()
    assert(questie.points[1][1]=='TOPRIGHT','a widget that becomes protected must be left alone')
    questie.protected=false
    questie.parent=scroll
    Maps:RestoreCombatFrame()
    assert(questie:GetParent()==scroll,'combat repair must not reparent addon widgets')
    combat=false; map.protected=mapProtected; Maps:LayoutCustomFrame()
    local before=questie.points[1]
    map.protected=true; combat=true; Maps.db.customFrame=false; Maps:Refresh()
    assert(Maps.customFrame:IsShown() and questie.points[1]==before,'combat defers all frame/anchor changes')
    combat=false; map.protected=nil; Maps:Refresh()
    assert(not Maps.customFrame:IsShown() and questie:GetParent()==scroll and info:GetParent()==map)
    assert(questie.scripts.OnClick==handler and not hidden:IsShown() and questie:GetScale()==1)
    Maps.db.customFrame=true; Maps:Refresh(); map:Maximize()
    assert(not Maps.customFrame:IsShown() and questie:GetParent()==scroll,'fullscreen restores native widget layout')
    map:Minimize(); assert(Maps.customFrame:IsShown() and questie:GetParent()==Maps.customFrame.buttons)
    Maps.db.customFrame=false; Maps:Refresh()
    LibStub=nil
    print('PASS: alpha frame docking, original addon callbacks, coordinates, restoration, fullscreen and combat guards.')
else
    assert(Maps.customFrame,'Forever installs modern chrome too')
    map:Show()
    Maps.db.customFrame=true; Maps:Refresh()
    assert(Maps.customFrame:IsShown() and Maps.foreverFrame.enabled)
    assert(map.BorderFrame:GetAlpha()==0 and not map.BorderFrame:IsMouseEnabled())
    assert(#map.NavBar.points==2 and map.NavBar:GetHeight()==28,'navigation has both edges and a fixed row height')
    assert(map.NavBar.regions[1]:GetAlpha()==0,'remove native navigation strip art')
    assert(map.overlayFrames[1]:GetAlpha()==0 and TomTomWorldFrame:GetAlpha()==0,'single modern coordinate presentation')
    assert(map.QuestLog.QuestsFrame.ScrollFrame.BorderFrame.Border:GetAlpha()==0,'replace quest-log ornamentation')
    assert(map.WorldMapTrackingOptionsButton:GetParent()==map
        and map.WorldMapTrackingOptionsButton.points[1][2]==scroll
        and map.WorldMapTrackingOptionsButton.points[1][1]=='TOPRIGHT',
        'native filter sits above the map beside the quest search')
    assert(map.SidePanelToggle.points[1][1]=='BOTTOMRIGHT' and map.SidePanelToggle.points[1][2]==scroll,
        'quest sidebar toggle stays at the lower map/quest boundary')
    local details=map.QuestLog.DetailsFrame
    assert(details.points[2][1]=='BOTTOMRIGHT' and details.points[2][2]==map.QuestLog,
        'quest detail bottom follows the available sidebar height')
    assert(details.ScrollFrame:GetHeight()==map.QuestLog:GetHeight()-76)
    local text=details.ScrollFrame.Contents.regions
    assert(text[1].textColor[1]==.9 and text[2].textColor[2]==.82,'quest body and headers contrast with dark background')
    assert(map.SidePanelToggle:Refresh()==map.QuestLog:IsShown(),'native sidebar callback retains map API')
    map.WorldMapTrackingPinButton:Hide()
    assert(map.lastNativeEvent=='WaypointLocationToggleUpdate','native pin hide callback retains map API')
    map.WorldMapTrackingPinButton:Show()
    map.WorldMapTrackingOptionsButton:Click()
    assert(map.filterClicked,'native filter handler remains usable')
    assert(map.BorderFrame.MaximizeMinimizeFrame:GetParent()==Maps.customFrame)
    assert(scroll.points[1][2]==map and scroll.points[2][4]==-337,
        'reserve native quest-log width beside the canvas')
    local art=C_Map.GetMapArtLayers(map:GetMapID())[1]
    local artRatio=art.layerHeight/art.layerWidth
    local left,top,right,bottom=Maps:GetCustomFrameInsets(map:GetWidth())
    local expectedHeight=(map:GetWidth()-left+right-map.questLogWidth)*artRatio-top+bottom+28
    assert(math.abs(map:GetHeight()-expectedHeight)<.00001,
        'Forever height fits map art after subtracting quest sidebar and reserving navigation')
    local beforeX=Maps.windowDB.x
    Maps.customHeader.scripts.OnDragStart()
    cursorX=cursorX+20; Maps.moveDriver.scripts.OnUpdate()
    Maps.customHeader.scripts.OnDragStop()
    assert(Maps.windowDB.x~=beforeX,'modern Forever title supports dragging')
    local rebuilds=0
    local createZoom=scroll.CreateZoomLevels
    scroll.CreateZoomLevels=function(self)
        rebuilds=rebuilds+1
        local a,b=self.points[1],self.points[2]
        local width=map:GetWidth()-a[4]+b[4]
        local height=map:GetHeight()+a[5]-b[5]
        assert(math.abs(height/width-artRatio)<.00001,
            'native rebuild must already see the final custom viewport ratio')
        createZoom(self)
    end
    map.QuestLog:Hide(); map:UpdateSpacerFrameAnchoring()
    assert(scroll.points[2][4]==-4,'closing quest log returns its space to the canvas')
    assert(math.abs(map:GetHeight()-((map:GetWidth()-left+right)*artRatio-top+bottom+28))<.00001,
        'collapsed sidebar expands the canvas without letterboxing')
    assert(rebuilds==1 and math.abs(scroll:GetCanvasScale()-scroll.zoomLevels[1].scale)<.00001,
        'collapsing the sidebar rebuilds fit zoom after restoring custom anchors')
    scroll.currentScale=scroll.zoomLevels[1].scale*2
    map.QuestLog:Show(); map:UpdateSpacerFrameAnchoring()
    assert(rebuilds==2,'each native sidebar update rebuilds once without an addon follow-up rebuild')
    assert(scroll.points[2][4]==-337 and math.abs(scroll:GetCanvasScale()-scroll.zoomLevels[1].scale)<.00001,
        'expanding the sidebar fits and centers using native zoom state')
    map:Maximize(); assert(not Maps.customFrame:IsShown() and map.BorderFrame:GetAlpha()==1)
    assert(map.BorderFrame.MaximizeMinimizeFrame:GetParent()==map.BorderFrame)
    assert(map.BorderFrame.MaximizeMinimizeFrame:GetFrameLevel()==501,
        'fullscreen toggle stays above native border artwork: '..tostring(map.BorderFrame.MaximizeMinimizeFrame:GetFrameLevel())..' parent '..tostring(Maps.foreverFrame.maximize.parent==map.BorderFrame))
    for i=1,3 do
        map:Minimize(); map:Maximize()
        assert(map.BorderFrame.MaximizeMinimizeFrame:GetFrameLevel()==501)
    end
    map:Minimize(); assert(Maps.customFrame:IsShown())
    Maps.db.customFrame=false; Maps:Refresh()
    assert(not Maps.customFrame:IsShown() and map.BorderFrame:GetAlpha()==1)
    assert(map.overlayFrames[1]:GetAlpha()==1 and TomTomWorldFrame:GetAlpha()==.8,'native mode restores coordinate presentations')
    assert(map.NavBar.regions[1]:GetAlpha()==1 and map.NavBar:GetHeight()==700,'restore native nav art and dimensions')
    assert(map.WorldMapTrackingOptionsButton:GetParent()==map,'restore original filter ownership')
    assert(map.QuestLog.DetailsFrame:GetHeight()==502 and map.QuestLog.DetailsFrame.ScrollFrame:GetHeight()==430,
        'native detail geometry restored')
    assert(map.QuestLog.DetailsFrame.ScrollFrame.Contents.regions[1].textColor[1]==.2,'restore parchment text colors')
    assert(scroll.points[1][2]==map.TitleCanvasSpacerFrame,'native anchors are restored')
    scroll.CreateZoomLevels=createZoom
    Maps.initialized=nil; Maps.db.foreverFrameAvailable=nil; Maps:Initialize()
    assert(Maps.db.customFrame==true and Maps.db.foreverFrameAvailable)
    Maps.db.customFrame=false; Maps:Initialize()
    assert(Maps.db.customFrame==false,'migration preserves later explicit native choice')
    Maps.initialized=true; Maps:Refresh()
    print('PASS: Forever modern frame, movement, quest sidebar, fullscreen, native restoration and migration.')
end

if era then
    combat=false; map.maximized=false; map:Show()
    local nova={worldBuffMapMarkerTypes={ony={name='Onyxia'},nef={name='Nefarian'}},data={layers={}}}
    LibStub=function(name)
        if name=='AceAddon-3.0' then return {GetAddon=function(_,addon)
            if addon=='NovaWorldBuffs' then return nova end
        end} end
    end
    local novaClicks=0
    local function Marker(text)
        local source=Widget(map); source:SetSize(23,23)
        source:SetAlpha(.8); source:EnableMouse(true)
        source:SetPoint('CENTER',map,'CENTER',200,-150)
        source.timerFrame=Widget(source); source.timerFrame.fs=Widget(source.timerFrame)
        source.timerFrame.fs:SetText(text)
        source.texture=Widget(source); source.texture:SetTexture(12345)
        source:SetScript('OnHide',function() source.timerFrame:Hide() end)
        source:SetScript('OnShow',function() source.timerFrame:Show() end)
        source:SetScript('OnMouseDown',function(owner,button)
            assert(owner==source and button=='LeftButton'); novaClicks=novaClicks+1
        end)
        return source
    end
    onyNWBWorldMap=Marker('3h48m'); nefNWBWorldMap=Marker('--')
    nefNWBWorldMap.fs=Widget(nefNWBWorldMap)
    nefNWBWorldMap.fs:SetText('Type /buffs to view all your characters world buffs.')
    -- Fresh reload: Nova creates all marker Frames shown, before HBD has
    -- acquired a pin for any of them on the currently opened unrelated zone.
    Maps.db.customFrame=true; Maps:Refresh()
    local ony=Maps.novaTimers.onyNWBWorldMap
    local nef=Maps.novaTimers.nefNWBWorldMap
    assert(not ony.button:IsShown() and not nef.button:IsShown() and Maps.novaRowHeight==0,
        'first map open must not treat unassigned, default-shown Nova frames as eligible timers')
    local function AcquireNovaPin(source)
        local pin=Widget(map); pin.icon=source
        source:SetParent(pin); source:ClearAllPoints(); source:SetPoint('CENTER',pin,'CENTER',0,0)
        return pin
    end
    local onyPin=AcquireNovaPin(onyNWBWorldMap)
    Maps:UpdateNovaTimers()
    assert(ony.button:IsShown() and not nef.button:IsShown(),'only markers assigned to actual map pins are eligible')
    onyPin:Hide(); Maps:UpdateNovaTimers()
    assert(not ony.button:IsShown(),'a hidden provider pin must not leave a timer visible')
    onyPin:Show(); Maps:UpdateNovaTimers()
    assert(ony.button:IsShown())
    AcquireNovaPin(nefNWBWorldMap)
    local originalAnchor=onyNWBWorldMap.points[1]
    Maps:Refresh()
    assert(ony.button:IsShown() and nef.button:IsShown() and Maps.novaRowHeight==24)
    assert(ony.text:GetText()=='3h48m' and nef.text:GetText()=='--','copy Nova timer text, including unknown values')
    assert(onyNWBWorldMap:GetAlpha()==0 and not onyNWBWorldMap:IsMouseEnabled())
    assert(onyNWBWorldMap:IsShown() and onyNWBWorldMap.timerFrame:IsShown(),
        'keep Nova Show/Hide state and original OnUpdate alive')
    assert(onyNWBWorldMap:GetParent()==onyPin and onyNWBWorldMap.points[1]==originalAnchor,
        'never move or reparent HereBeDragons pins')
    ony.button.scripts.OnMouseDown(ony.button,'LeftButton'); assert(novaClicks==1)
    local oldTooltip=GameTooltip
    local tooltipLines={}
    GameTooltip={SetOwner=function() end,SetText=function() end,Show=function() end,
        AddLine=function(_,text,r,g,b,wrap) tooltipLines[#tooltipLines+1]={text=text,wrap=wrap} end}
    ony.button.scripts.OnEnter()
    local foundHint=false
    for _,line in ipairs(tooltipLines) do
        if line.text==nefNWBWorldMap.fs:GetText() then foundHint=line.wrap==true end
    end
    assert(foundHint,'every mirrored buff icon shows the complete wrapped Nova /buffs hint')
    GameTooltip=oldTooltip
    onyNWBWorldMap:Hide(); Maps:UpdateNovaTimers()
    assert(not ony.button:IsShown() and nef.button:IsShown(),'native zone/faction/settings visibility is authoritative')
    nefNWBWorldMap:Hide(); Maps.customFrame.scripts.OnUpdate(Maps.customFrame,.2)
    assert(Maps.novaRowHeight==0,'zones without Nova markers reserve no timer row')
    onyNWBWorldMap:Show(); Maps.customFrame.scripts.OnUpdate(Maps.customFrame,.2)
    assert(Maps.novaRowHeight==24 and ony.button:IsShown())
    combat=true; Maps.db.customFrame=false
    onyNWBWorldMap.timerFrame.fs:SetText('3h47m'); Maps:UpdateNovaTimers()
    assert(ony.text:GetText()=='3h47m' and onyNWBWorldMap:GetAlpha()==0,
        'timer text can keep updating while original restoration waits for combat')
    combat=false; Maps:Refresh()
    assert(not ony.button:IsShown() and Maps.novaRowHeight==0)
    assert(onyNWBWorldMap:GetAlpha()==.8 and onyNWBWorldMap:IsMouseEnabled())
    assert(onyNWBWorldMap.points[1]==originalAnchor)
    Maps.db.customFrame=true; Maps:Refresh(); map:Maximize()
    assert(onyNWBWorldMap:GetAlpha()==.8 and not ony.button:IsShown(),'fullscreen restores the original Nova display')
    map:Minimize(); assert(onyNWBWorldMap:GetAlpha()==0 and ony.button:IsShown())
    nova.data.layers[99]={}; ony99NWBWorldMap=Marker('2h10m')
    Maps:Refresh(); assert(Maps.novaTimers.ony99NWBWorldMap.layer==99,'discover late-created layer timers')
    nova.data.layers[77]={}; nef77NWBWorldMap=Marker('protected'); nef77NWBWorldMap.protected=true
    Maps:Refresh(); assert(not Maps.novaTimers.nef77NWBWorldMap,'skip protected source frames')
    local oldSource=onyNWBWorldMap
    onyNWBWorldMap=Marker('replacement')
    Maps:Refresh()
    assert(not Maps.novaTimers.onyNWBWorldMap.button:IsShown(),'a recreated unassigned marker must stay hidden too')
    assert(Maps.novaTimers.onyNWBWorldMap.source==onyNWBWorldMap and oldSource:GetAlpha()==.8,
        'handle Nova recreating a marker without leaving the old source masked')
    Maps.db.customFrame=false; Maps:Refresh()
    LibStub=nil; onyNWBWorldMap=nil; nefNWBWorldMap=nil; ony99NWBWorldMap=nil; nef77NWBWorldMap=nil
    print('PASS: Nova source-driven zone/layer visibility, live/unknown timers, click forwarding, no pin movement, restoration and combat deferral.')
end

-- The native CVar is the source of truth, including edits outside our menu.
do
    local opacity=.35
    local writes=0
    local previousCVar,previousNative=C_CVar,WorldMapFrame_SetOpacity
    C_CVar={GetCVar=function(key) assert(key=='worldMapOpacity'); return tostring(opacity) end,
        SetCVar=function(key,value) writes=writes+1; assert(key=='worldMapOpacity'); opacity=tonumber(value); Event('CVAR_UPDATE',key) end}
    local nativeCalls=0
    WorldMapFrame_SetOpacity=function(value)
        nativeCalls=nativeCalls+1
        map:SetAlpha(1-.5*value); scroll:SetAlpha(1-.65*value)
    end
    Maps:ApplyMapOpacity(); assert(Maps:GetMapTransparency()==.35 and nativeCalls==1)
    Maps.optionsUI.opacity.scripts.OnValueChanged(Maps.optionsUI.opacity,60)
    assert(opacity==.6 and math.abs(map:GetAlpha()-.7)<.000001 and math.abs(scroll:GetAlpha()-.61)<.000001)
    local slider=Maps.optionsUI.opacity
    local beforeWrites=writes
    slider.scripts.OnMouseDown(slider,'LeftButton')
    slider:SetValue(20); slider:SetValue(70)
    assert(opacity==.6 and writes==beforeWrites,'drag preview must not trigger native CVar listeners')
    assert(Maps:GetMapTransparency()==.7 and math.abs(map:GetAlpha()-.65)<.000001)
    -- An unrelated UI refresh must retain the pending value, not read the old CVar.
    Event('CVAR_UPDATE','worldMapOpacity')
    assert(Maps:GetMapTransparency()==.7 and slider.value==70)
    slider.scripts.OnMouseUp(slider,'LeftButton')
    assert(opacity==.7 and writes==beforeWrites+1 and Maps.opacityPreview==nil)
    slider.scripts.OnMouseDown(slider,'LeftButton'); slider:SetValue(60)
    slider.scripts.OnHide(slider)
    assert(opacity==.6 and Maps.opacityDragSlider==nil,'hiding commits the last preview')
    if not era then
        local previousFader=PlayerMovementFrameFader
        local registered=true
        PlayerMovementFrameFader={RemoveFrame=function(frame)
            assert(frame==map); registered=false; frame:SetAlpha(1)
        end}
        Maps:ApplyMapOpacity()
        if registered then map:SetAlpha(1) end
        assert(not registered and math.abs(map:GetAlpha()-.7)<.000001,
            'native movement fader must not undo selected map opacity')
        PlayerMovementFrameFader=previousFader
    end
    if era then
        Maps.db.customFrame=true; Maps:Refresh(); local modern=map:GetAlpha()
        Maps.db.customFrame=false; Maps:Refresh(); assert(map:GetAlpha()==modern and opacity==.6)
    end
    map:Maximize(); assert(map:GetAlpha()==1 and scroll:GetAlpha()==1 and opacity==.6)
    map:Minimize(); assert(math.abs(map:GetAlpha()-.7)<.000001)
    opacity=.3; Event('CVAR_UPDATE','WORLD_MAP_OPACITY')
    assert(Maps.optionsUI.opacity.value==30 and math.abs(map:GetAlpha()-.85)<.000001, tostring(Maps.optionsUI.opacity.value)..' / '..tostring(map:GetAlpha())..' / '..tostring(opacity))
    if era then
        GameTooltip=Widget(UIParent)
        Maps.db.customFrame=true; Maps:Refresh()
        local header=Maps.customHeader
        header.scripts.OnClick(header,'RightButton')
        local popup=Maps.opacityPopup
        assert(popup:IsShown() and popup.slider.value==30)
        assert(popup:GetWidth()==260 and popup:GetHeight()==70 and popup.points[1][1]=='BOTTOMLEFT'
            and popup.points[1][3]=='TOPLEFT','prefer compact popup above the title')
        local hover=false
        popup.IsMouseOver=function() return hover end
        hover=true; Event('GLOBAL_MOUSE_DOWN','LeftButton'); assert(popup:IsShown(),'inside click must retain the slider')
        hover=false; Event('GLOBAL_MOUSE_DOWN','LeftButton'); assert(not popup:IsShown(),'outside click dismisses without intercepting the click')
        header.scripts.OnClick(header,'RightButton')
        local oldHover=header.IsMouseOver
        header.IsMouseOver=function() return true end
        Event('GLOBAL_MOUSE_DOWN','RightButton'); assert(popup:IsShown())
        header.scripts.OnClick(header,'RightButton'); assert(not popup:IsShown(),'second title right-click must not reopen the popup')
        header.IsMouseOver=oldHover; header.scripts.OnClick(header,'RightButton')
        local oldTop,oldLeft,oldWidth=header.GetTop,map.GetLeft,map.GetWidth
        header.GetTop=function() return UIParent:GetHeight()-1 end
        map.GetLeft=function() return 10 end; map.GetWidth=function() return 500 end
        Maps:PlaceOpacityPopup(header); assert(popup.points[1][1]=='TOPLEFT' and popup.points[1][3]=='TOPRIGHT')
        map.GetLeft=function() return 1200 end
        Maps:PlaceOpacityPopup(header); assert(popup.points[1][1]=='TOPRIGHT' and popup.points[1][3]=='TOPLEFT')
        map.GetLeft=function() return 10 end; map.GetWidth=function() return 1900 end
        Maps:PlaceOpacityPopup(header); assert(popup.points[1][3]=='BOTTOMLEFT')
        header.GetTop,map.GetLeft,map.GetWidth=oldTop,oldLeft,oldWidth
        Maps:PlaceOpacityPopup(header)
        popup.slider:SetValue(42)
        assert(opacity==.42 and Maps.optionsUI.opacity.value==42 and popup.slider.value==42)
        local beforeQuick=writes
        popup.slider.scripts.OnMouseDown(popup.slider,'LeftButton')
        popup.slider:SetValue(55)
        assert(opacity==.42 and writes==beforeQuick and Maps.optionsUI.opacity.value==55)
        popup.slider.scripts.OnMouseUp(popup.slider,'LeftButton')
        assert(opacity==.55 and writes==beforeQuick+1)
        opacity=.25; Event('CVAR_UPDATE','worldMapOpacity'); assert(popup.slider.value==25)
        header.scripts.OnClick(header,'RightButton'); assert(not popup:IsShown())
        header.scripts.OnClick(header,'RightButton'); map:Hide(); assert(not popup:IsShown())
        map:Show(); header.scripts.OnClick(header,'RightButton'); map:Maximize()
        assert(not popup:IsShown()); map:Minimize()
        local escaped=false
        for _,name in ipairs(UISpecialFrames) do if name=='PatchToolsMapsOpacityPopup' then escaped=true end end
        assert(escaped,'quick opacity popup must support Escape dismissal')
        Maps.db.customFrame=false; Maps:Refresh()
    end
    combat=true; local before=map:GetAlpha(); Maps:SetMapTransparency(.8)
    assert(opacity==.8 and map:GetAlpha()==before,'combat must defer map alpha calls')
    combat=false; Event('PLAYER_REGEN_ENABLED'); assert(math.abs(map:GetAlpha()-.6)<.000001)
    C_CVar=nil; WorldMapFrame_SetOpacity=nil
    Maps:SetMapTransparency(2); assert(Maps.db.transparency==1 and map:GetAlpha()==.5 and scroll:GetAlpha()==.35)
    Maps:SetMapTransparency(0/0); assert(Maps.db.transparency==0)
    C_CVar,WorldMapFrame_SetOpacity=previousCVar,previousNative
    Maps.db.transparency=nil
end
print('PASS: shared native map opacity, external CVar edits, fullscreen policy, combat deferral and clients without native opacity helpers.')

if era then
    local container=Widget(canvas); container:SetSize(40,40); container:SetAlpha(.8)
    local checkbox=Widget(container); checkbox:SetSize(24,24); checkbox:SetPoint('TOPLEFT',100,-50)
    checkbox:EnableMouse(true); checkbox:SetChecked(true)
    checkbox.label=Widget(container); checkbox.label:SetPoint('LEFT',checkbox,'RIGHT',0,0)
    container.heatmap_checkbox=checkbox; DeathlogHeatmapCheckbox=checkbox
    local clicked=0
    checkbox:SetScript('OnClick',function()
        clicked=clicked+1; checkbox:SetChecked(not checkbox:GetChecked())
        container:SetParent(canvas) -- As Deathlog's own applySettings does.
    end)
    local handler=checkbox.scripts.OnClick
    Maps.db.customFrame=true; Maps:Refresh()
    local action=Maps.deathlogControl.button
    assert(action:GetParent()==Maps.customFrame.buttons and action:IsShown())
    assert(action.border.texture==136430 and action.icon.vertexColor[1]==1 and rawget(action,"state")==nil)
    assert(container:GetParent()==canvas and container:GetWidth()==40 and container:GetAlpha()==0)
    assert(checkbox:GetParent()==container and checkbox.label:GetParent()==container)
    assert(checkbox.points[1][1]=='TOPLEFT' and checkbox.scripts.OnClick==handler and not checkbox:IsMouseEnabled())
    action.scripts.OnClick(action,'LeftButton')
    assert(clicked==1 and not checkbox:GetChecked() and not action.icon.desaturated and rawget(action,"state")==nil)
    action.scripts.OnClick(action,'RightButton'); assert(clicked==1)
    GameTooltip=Widget(UIParent)
    action.scripts.OnEnter(); assert(GameTooltip.text:find(Maps:T('STATE_OFF'),1,true))
    assert(GameTooltip.anchor=='ANCHOR_TOP' and GameTooltip.points[1][1]=='BOTTOM'
        and GameTooltip.points[1][2]==action and GameTooltip.points[1][3]=='TOP')
    container:Hide(); Maps:Refresh(); assert(not action:IsShown(),'respect Deathlog checkbox visibility preference')
    container:Show(); Maps:Refresh(); assert(action:IsShown())
    local stats=Widget(UIParent); DeathlogHeatmapCheckbox=Widget(stats)
    Maps:Refresh(); assert(Maps.deathlogControl.checkbox==checkbox,'ignore statistics-window checkbox')
    combat=true; action.scripts.OnClick(action,'LeftButton'); assert(clicked==1,'defer native toggle in combat')
    Maps.db.customFrame=false; Maps:Refresh(); assert(container:GetAlpha()==0)
    combat=false; Event('PLAYER_REGEN_ENABLED')
    assert(container:GetParent()==canvas and container:GetAlpha()==.8 and checkbox:IsMouseEnabled())
    assert(not action:IsShown() and checkbox.scripts.OnClick==handler)
    Maps.db.customFrame=true; Maps:Refresh(); map:Maximize()
    assert(container:GetAlpha()==.8 and not action:IsShown())
    map:Minimize(); assert(container:GetAlpha()==0 and action:IsShown())
    Maps.db.customFrame=false; Maps:Refresh(); DeathlogHeatmapCheckbox=nil
    print('PASS: Deathlog header icon toggles the original handler, mirrors active/visible state, keeps native anchors untouched and restores Classic/fullscreen behavior.')

    -- Simple action registrations and automatic toolbar overflow.
    Maps.db.customFrame=true
    local oldWidgets=#Maps.frameWidgets
    local clicks,visible,active=0,true,false
    local ok,button=Maps:RegisterMapAction('Test.simple',{
        icon=134400,tooltip='Test action',isActive=function() return active end,
        isShown=function() return visible end,onClick=function() clicks=clicks+1; active=not active end})
    assert(ok and not Maps:RegisterMapAction('Test.simple',{icon=134400,onClick=function() end}))
    assert(not Maps:RegisterMapAction('Invalid',{icon=134400}))
    Maps:Refresh(); button.scripts.OnClick(button,'LeftButton')
    assert(clicks==1 and not button.icon.desaturated)
    visible=false; Maps:Refresh(); assert(not button:IsShown())
    local external=Widget(map); external:SetSize(24,24)
    local entered=0
    external:SetScript('OnEnter',function()
        entered=entered+1; GameTooltip:SetOwner(external,'ANCHOR_BOTTOM')
        GameTooltip:SetText('External addon tooltip'); GameTooltip:Show()
    end)
    local originalEnter=external.scripts.OnEnter
    assert(Maps:RegisterFrameWidget('Test.externalTooltip',external,'buttons'))
    assert(external.scripts.OnEnter==originalEnter,'do not hook foreign tooltip scripts')
    Maps:Refresh(); external.scripts.OnEnter()
    assert(entered==1 and GameTooltip.text=='External addon tooltip' and GameTooltip.anchor=='ANCHOR_BOTTOM',
        'external addons keep their own tooltip placement without jumping')
    local elsewhere=Widget(UIParent)
    GameTooltip:SetOwner(elsewhere,'ANCHOR_BOTTOM'); GameTooltip:ClearAllPoints()
    Maps:PositionHeaderTooltip(external); assert(#GameTooltip.points==0,'leave unrelated tooltips untouched')
    Maps.db.customFrame=false; Maps:Refresh()
    GameTooltip:SetOwner(external,'ANCHOR_BOTTOM'); GameTooltip:ClearAllPoints()
    Maps:PositionHeaderTooltip(external); assert(#GameTooltip.points==0,'Classic keeps native tooltip placement')
    Maps.db.customFrame=true
    for i=1,30 do assert(Maps:RegisterMapAction('Test.extra'..i,{icon=134400,onClick=function() end})) end
    Maps:Refresh()
    local toolbar=Maps:GetToolbarLayout(500)
    assert(toolbar.stacked and toolbar.rows>1 and toolbar.extraHeight==toolbar.rows*27)
    for _,item in pairs(toolbar.items) do assert(item.x+item.width<=482+.00001) end
    local _,top=Maps:GetCustomFrameInsets(500); assert(top==-36-toolbar.extraHeight)
    local previousScale=Maps.windowDB.scale
    for _,factor in ipairs({.6,1,2}) do
        Maps.windowDB.scale=factor; Maps:Refresh()
        assert(math.abs(map:GetHeight()-Maps:GetCustomFrameHeight(map:GetWidth()))<.00001,
            'toolbar row changes must preserve the map viewport aspect ratio while resizing')
    end
    Maps.windowDB.scale=previousScale
    -- Remove fixture-only registrations, preserving the live adapters.
    for i=#Maps.frameWidgets,oldWidgets+1,-1 do
        local entry=table.remove(Maps.frameWidgets,i); entry.frame:Hide(); Maps.mapActions[entry.id]=nil
    end
    Maps:Refresh(); assert(not Maps:GetToolbarLayout(2000).stacked)
    print('PASS: simple icon action API, click/state/visibility updates, duplicate validation and title-above-toolbar wrapping without horizontal overflow.')
end

if era then
    combat=false; map.maximized=false; Maps.db.customFrame=true
    local nativeClick=WorldMapFrameCloseButton:GetScript('OnClick')
    Maps.nativeCloseAppearance.mouse=true
    for _,factor in ipairs({.6,.7,1,2}) do
        map:Show(); Maps.windowDB.scale=factor; Maps:Refresh()
        local close=Maps.customCloseButton
        assert(close:IsShown() and close:GetWidth()==32 and close:GetHeight()==32)
        local point,relative,relativePoint,x,y=close:GetPoint(1)
        assert(point=='TOPRIGHT' and relative==map and relativePoint=='TOPRIGHT' and x==-4 and y==-3)
        assert(close:GetScale()==1,'close hit area stays fixed')
        assert(HasTemplate(close,'UIPanelCloseButton') and not HasTemplate(close,'SecureActionButtonTemplate'))
        assert(close:GetParent()==map and not map:IsProtected(),'our close control must not protect the map')
        assert(close:GetScript('OnClick')==nil,'retain the inherited XML handler without addon click forwarding')
        close:Click('LeftButton'); assert(not map:IsShown())
    end
    map:Show(); Maps.windowDB.x=.17; Maps.windowDB.y=.82; Maps:Refresh()
    local width,height=map:GetSize()
    local wanted={map:GetPoint(1)}
    combat=true
    for _=1,2 do
        map:Show()
        -- Native Minimize resets dimensions and the panel manager resets anchors
        -- after OnShow. This is distinct from resetting only the canvas insets.
        map:SetSize(610,438); map:ClearAllPoints(); map:SetPoint('TOPLEFT',UIParent,'TOPLEFT',0,-104)
        scroll:ClearAllPoints(); scroll:SetPoint('TOPLEFT',map,'TOPLEFT',20,-22)
        scroll:SetPoint('BOTTOMRIGHT',map,'BOTTOMRIGHT',-10,28)
        Maps:Refresh()
        assert(map:GetWidth()==width and map:GetHeight()==height,'combat opening restores saved outer dimensions')
        local actual={map:GetPoint(1)}
        for i=1,5 do assert(actual[i]==wanted[i],'combat opening restores saved window position') end
        assert(scroll.points[1][4]==4 and scroll.points[1][5]==-36,'combat canvas remains aligned')
        Maps.customCloseButton:Click('LeftButton',true); assert(map:IsShown())
        Maps.customCloseButton:Click('LeftButton'); assert(not map:IsShown(),'native XML close works in combat')
    end
    map:Show(); assert(PressEscape() and not map:IsShown(),'native Escape closes in combat')
    assert(not escapeTarget,'no override binding should remain')
    map.protected=true; map.width=610
    Maps:RestoreCombatWindow(); assert(map:GetWidth()==610,'respect protection introduced by other addons')
    map.protected=nil; combat=false; map:Show(); Maps:Refresh()
    Maps.db.customFrame=false; Maps:Refresh()
    assert(not Maps.customCloseButton:IsShown() and WorldMapFrameCloseButton:IsMouseEnabled())
    assert(WorldMapFrameCloseButton:GetScript('OnClick')==nativeClick)
    Maps.db.customFrame=true; Maps:Refresh()
    map:Maximize(); assert(not Maps.customCloseButton:IsShown())
    map:Minimize(); assert(Maps.customCloseButton:IsShown())
    print('PASS: unprotected native close, saved combat window dimensions/position, native Escape and Classic/fullscreen restoration.')
end

if era then
    combat=false; map.protected=nil; map.maximized=false; Maps.db.customFrame=true
    Maps.db.extendedZoom=true; Maps.db.resizable=true; Maps.db.movable=true
    map:Show(); Maps:Refresh()
    scroll.currentScale=scroll.zoomLevels[1].scale; Maps.extraZoomScale=nil
    local secureBefore=secureCalls
    combat=true
    Wheel(1)
    assert(Maps.zoomDiagnostics.reason=='applied' and scroll.currentScale>scroll.zoomLevels[1].scale,
        'unprotected Era map supports the extended wheel zoom in combat')
    local previousMouseDown=IsMouseButtonDown
    IsMouseButtonDown=function() return true end
    local width=map:GetWidth()
    cursorX,cursorY=500,500
    Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
    assert(Maps.resizing and Maps.resizeGrip.scripts.OnUpdate)
    Event('PLAYER_REGEN_DISABLED')
    assert(Maps.resizing,'combat alone must not cancel an unprotected resize')
    cursorX,cursorY=580,460
    Maps.resizeGrip.scripts.OnUpdate()
    assert(map:GetWidth()>width,'dragging the corner changes size during combat')
    Maps.resizeGrip.scripts.OnMouseUp()
    assert(not Maps.resizing and Maps.combatWindow.width==map:GetWidth())
    Maps.dragBar.scripts.OnDragStart()
    assert(Maps.moving)
    local x=Maps.windowDB.x
    cursorX=cursorX+40; Maps.moveDriver.scripts.OnUpdate()
    assert(Maps.windowDB.x~=x,'header movement also works in combat')
    Maps.dragBar.scripts.OnDragStop()
    assert(secureCalls==secureBefore,'ordinary combat map operations must not rely on securecallfunction')
    Maps.resizeGrip.scripts.OnMouseDown(Maps.resizeGrip,'LeftButton')
    width=map:GetWidth(); map.protected=true
    cursorX=cursorX+40; Maps.resizeGrip.scripts.OnUpdate()
    assert(not Maps.resizing and map:GetWidth()==width,'protection appearing mid-drag stops without mutation')
    local canvas=map:GetCanvas(); map.protected=nil; canvas.protected=true
    assert(not Maps:CanUseMapInCombat(),'protected canvas prevents extended zoom and resize')
    canvas.protected=nil; combat=false; IsMouseButtonDown=previousMouseDown
    Maps:Refresh()
    print('PASS: combat wheel zoom, resizing and movement on unprotected Era frames; live protection guards.')
end

local account=PatchToolsMapsDB
local first=Maps.windowDB
first.scale=.7; first.x=.3; first.y=.9
local register=PT.RegisterOptionsPage
PT.RegisterOptionsPage=function() return false end
PatchToolsMapsCharacterDB=nil; Maps.initialized=nil; Maps:Initialize()
assert(Maps.windowDB~=first and Maps.windowDB.scale==1 and Maps.windowDB.x==.2)
Maps.windowDB.scale=1.2
PatchToolsMapsCharacterDB=first; Maps:Initialize()
assert(Maps.windowDB.scale==.7 and Maps.windowDB.x==.3 and Maps.db==account)
Maps:ResetWindow(); Maps:Initialize()
assert(Maps.windowDB.scale==1 and Maps.windowDB.x==nil,'reset survives another initialization')
assert(account.scale==1 and account.x==.2,'legacy global geometry remains unchanged')
PT.RegisterOptionsPage=register
print('PASS: map character migration, isolation and reset without importing old geometry again.')

-- Startup tracing must survive first activation, without changing the canvas.
do
    local secureVariable=issecurevariable
    local stackFunction=debugstack
    local stackCalls=0
    debugstack=function(start,count,tail)
        assert(start==3 and count==12 and tail==0,'capture a bounded caller stack')
        stackCalls=stackCalls+1
        return 'synthetic first caller\nsynthetic parent'
    end
    local unsafe=false
    issecurevariable=function(object,key)
        if object==scroll and key=="targetScrollY" and unsafe then return false,"synthetic-owner" end
        return true
    end
    Maps.scrollSecurityStarted=nil; Maps.scrollSecurityStartup=nil
    Maps.scrollSecurityEnabled=nil; Maps.scrollSecurityRows=nil; Maps.scrollSecurityLast=nil
    Maps.scrollSecurityOrigin=nil
    local originalY=rawget(scroll,'targetScrollY')
    Maps:StartScrollSecurity()
    assert(#Maps.scrollSecurityRows==1 and Maps.scrollSecurityRows[1]=='before addon setup: secure')
    unsafe=true; Maps:CaptureScrollSecurity('after synthetic layout')
    assert(stackCalls==1 and Maps.scrollSecurityOrigin.stage=='after synthetic layout')
    unsafe=false; Maps:CaptureScrollSecurity('clean again')
    unsafe=true; Maps:CaptureScrollSecurity('later unsafe state')
    assert(stackCalls==1 and Maps.scrollSecurityOrigin.stack:find('synthetic first caller',1,true),
        'retain the first caller chain instead of replacing it with later symptoms')
    Maps:StartScrollSecurity()
    assert(#Maps.scrollSecurityRows==4,'startup is idempotent')
    Maps:ToggleScrollSecurity()
    assert(#Maps.scrollSecurityRows==4 and Maps.scrollSecurityRows[2]:find('synthetic-owner',1,true),
        'enabling diagnosis must retain the first observed startup transition')
    assert(rawget(scroll,'targetScrollY')==originalY,'diagnosis must not write canvas fields')
    Maps:ToggleScrollSecurity()
    unsafe=false; Maps:CaptureScrollSecurity('disabled')
    assert(#Maps.scrollSecurityRows==4,'disabled trace must stop collecting')
    Maps.scrollSecurityEnabled=nil; Maps.scrollSecurityRows=nil; Maps.scrollSecurityLast=nil
    issecurevariable=secureVariable
    debugstack=stackFunction; Maps.scrollSecurityOrigin=nil
    print('PASS: bounded startup ownership history survives activation and never writes canvas state.')
end
-- Manually enabled ownership tracing remains bounded and preserves returns.
local previousSecureVariable=issecurevariable
local unsafeScroll=false
issecurevariable=function(object,key)
    if object==scroll and key=="targetScrollY" and unsafeScroll then return false,"PatchToolsMaps" end
    return true
end
Maps.scrollSecurityEnabled=nil
Maps:CaptureScrollSecurity("disabled")
assert(not Maps.scrollSecurityRows)
Maps:ToggleScrollSecurity()
assert(#Maps.scrollSecurityRows==1)
local first,second,third=Maps:CallMapFunction(function() unsafeScroll=true; return 1,nil,3 end)
assert(first==1 and second==nil and third==3)
assert(#Maps.scrollSecurityRows==2 and Maps.scrollSecurityRows[2]:find("targetScrollY",1,true))
for i=1,80 do unsafeScroll=not unsafeScroll; Maps:CaptureScrollSecurity("test") end
assert(#Maps.scrollSecurityRows==24)
Maps:ToggleScrollSecurity()
assert(not Maps.scrollSecurityEnabled)
issecurevariable=previousSecureVariable
print('PASS: opt-in ownership trace records transitions without changing native return values.')

do
    local nativeMap=Maps.map
    local secureVariable,hook=issecurevariable,hooksecurefunc
    local unsafe=false
    local calls,hooks=0,0
    local observed={CreateZoomLevels=function() calls=calls+1; unsafe=true; return 1,nil,3,nil end}
    Maps.map={ScrollContainer=observed}
    hooksecurefunc=function(...) hooks=hooks+1; return hook(...) end
    issecurevariable=function(object,key)
        if object==observed and key=='targetScrollY' and unsafe then return false,'test-owner' end
        return true
    end
    Maps.scrollSecurityEnabled=nil; Maps.scrollSecurityRows=nil; Maps.scrollSecurityLast=nil
    Maps:InstallScrollSecurityHooks(nil)
    Maps:InstallScrollSecurityHooks(observed)
    Maps:InstallScrollSecurityHooks(observed)
    assert(hooks==1,'repeat install must not duplicate hooks; missing methods skipped')
    local returned=table.pack(observed:CreateZoomLevels())
    assert(returned.n==4 and returned[1]==1 and returned[2]==nil and returned[3]==3 and returned[4]==nil)
    assert(calls==1 and not Maps.scrollSecurityRows,'disabled hooks must not record or execute native code again')
    unsafe=false; Maps:ToggleScrollSecurity()
    observed:CreateZoomLevels()
    assert(#Maps.scrollSecurityRows==2 and Maps.scrollSecurityRows[2]:find('after native CreateZoomLevels',1,true))
    observed.ResetZoom=function() calls=calls+1; unsafe=false end
    Maps:InstallScrollSecurityHooks(observed)
    assert(hooks==2,'methods added after initial installation must get one hook')
    observed:ResetZoom()
    assert(calls==3 and Maps.scrollSecurityRows[3]=='after native ResetZoom: secure')
    issecurevariable=nil
    local rows=#Maps.scrollSecurityRows
    observed:CreateZoomLevels()
    assert(#Maps.scrollSecurityRows==rows,'missing security API must be a no-op')
    hooksecurefunc=nil
    Maps:InstallScrollSecurityHooks({CreateZoomLevels=function() end})
    hooksecurefunc=hook; issecurevariable=secureVariable; Maps.map=nativeMap
    Maps.scrollSecurityEnabled=nil; Maps.scrollSecurityRows=nil; Maps.scrollSecurityLast=nil
    print('PASS: passive method hooks are idempotent, tolerate missing APIs, preserve nil return holes and attribute observed stages.')
end

if not era then
    local oldCombat,oldProtected,oldMaximized=combat,map.protected,map.maximized
    local oldStyle,oldMovable=Maps.db.customFrame,Maps.db.movable
    Maps.db.customFrame=true; Maps.db.movable=true
    combat=false; map.protected=nil; map.maximized=false; Maps:Refresh()
    combat=true
    local width,height,scale=map:GetWidth(),map:GetHeight(),map:GetScale()
    local builds=nativeZoomBuilds
    local apply=Maps.ApplyWindow
    Maps.ApplyWindow=function() error('combat drag must not perform full layout') end
    Maps.dragBar.scripts.OnDragStart(); assert(Maps.moving,'unprotected Forever map can move in combat')
    local x=Maps.windowDB.x
    cursorX=cursorX+50
    Maps.moveDriver.scripts.OnUpdate()
    Maps.dragBar.scripts.OnDragStop()
    assert(Maps.windowDB.x~=x and not Maps.moving)
    Maps:RestoreCombatWindow()
    assert(map:GetWidth()==width and map:GetHeight()==height and map:GetScale()==scale and nativeZoomBuilds==builds,
        'combat movement preserves dimensions and does not rebuild zoom')
    map.protected=true
    Maps.dragBar.scripts.OnDragStart(); assert(not Maps.moving,'protected frames remain blocked')
    Maps.ApplyWindow=apply
    combat,map.protected,map.maximized=oldCombat,oldProtected,oldMaximized
    Maps.db.customFrame,Maps.db.movable=oldStyle,oldMovable
    local buildsBefore=nativeZoomBuilds
    Maps:QueueForeverViewportRefresh()
    assert(nativeZoomBuilds==buildsBefore,
        'queued presentation refresh must never rebuild shared native zoom state')
    -- Scope regression, not an emulation of WoW's taint engine: native input
    -- reads and writes must occur inside the barrier, and the diagnostic
    -- mirror must not become an input to the next native operation.
    local secure=securecallfunction
    Maps:ClearExtraZoom()
    Maps.db.extendedZoom=true; scroll.currentScale=2
    local pan=scroll.InstantPanAndZoom
    scroll.InstantPanAndZoom=function() error('addon must not initiate Forever pan/zoom') end
    scroll.overview='scope-test'
    Wheel(1)
    assert(scroll.currentScale==2 and not Maps.extraZoomScale)
    combat=true; Wheel(-1); combat=false
    assert(Maps.zoomDiagnostics.reason=='native-only')
    scroll.overview=nil
    Wheel(-1); assert(scroll.currentScale==1,'native wheel handler remains active')
    Wheel(1); assert(scroll.currentScale==2,'native zoom works outside combat')
    combat=true; Wheel(-1); combat=false
    assert(scroll.currentScale==1,'native zoom works in combat')
    scroll.InstantPanAndZoom=pan
    print('PASS: Forever keeps native zoom in control outside and inside combat without addon pan calls.')
end

if not era then
    local inputs=0
    local function NativeInput(pin,button)
        assert(not combat,'native marker input configuration must wait for combat end')
        inputs=inputs+1
    end
    MapCanvasPinMixin={CheckMouseButtonPassthrough=NativeInput}
    SuperTrackablePinMixin={UpdateMousePropagation=NativeInput}
    local prototype={CheckMouseButtonPassthrough=NativeInput,UpdateMousePropagation=NativeInput}
    _G.PTTestQuestPinMixin=prototype
    local pin={GetMap=function() return map end,CheckMouseButtonPassthrough=NativeInput,
        UpdateMousePropagation=NativeInput}
    map.pinPools={quest={EnumerateActive=function() return ipairs({pin}) end}}
    -- Pool enumeration returns pins, unlike ipairs' numeric index.
    map.pinPools.quest.EnumerateActive=function()
        local used=false
        return function() if not used then used=true; return pin end end
    end
    Maps:InstallCombatPinInput()
    local function CheckTemplates()
        assert(MapCanvasPinMixin.CheckMouseButtonPassthrough==NativeInput)
        assert(SuperTrackablePinMixin.UpdateMousePropagation==NativeInput)
        assert(prototype.CheckMouseButtonPassthrough==NativeInput and prototype.UpdateMousePropagation==NativeInput)
    end
    assert(Maps.pinInputGuard)
    CheckTemplates()
    pin:CheckMouseButtonPassthrough('RightButton'); assert(inputs==1)
    combat=true
    pin:CheckMouseButtonPassthrough('RightButton'); pin:UpdateMousePropagation()
    assert(inputs==1 and Maps.pinInputGuard:PendingCount()==2)
    local fresh={GetMap=pin.GetMap,CheckMouseButtonPassthrough=prototype.CheckMouseButtonPassthrough}
    fresh.UpdateMousePropagation=prototype.UpdateMousePropagation
    local forbidden={GetMap=pin.GetMap,IsForbidden=function() return true end,CheckMouseButtonPassthrough=NativeInput}
    local foreign={GetMap=pin.GetMap,CheckMouseButtonPassthrough=NativeInput}
    _G.PTTestOtherCanvasPin=foreign
    local active={[fresh]=true,[forbidden]=true}
    local nativeWaypoint={GetMap=pin.GetMap,CheckMouseButtonPassthrough=NativeInput}
    local add=function() end
    map.pinPools.WaypointLocationPinTemplate={AddObject=add,
        EnumerateActive=function() return pairs({[nativeWaypoint]=true}) end}
    map.pinPools.first={EnumerateActive=function() return pairs(active) end, AddObject=function() end}
    scroll:MarkCanvasDirty()
    fresh:UpdateMousePropagation()
    fresh:CheckMouseButtonPassthrough('RightButton')
    assert(inputs==1 and Maps.pinInputGuard:PendingCount()==4,
        'first active pin is guarded before OnAcquired and passthrough')
    Maps.pinInputEvents.scripts.OnEvent(nil,'ADDON_LOADED')
    CheckTemplates()
    assert(foreign.CheckMouseButtonPassthrough==NativeInput and forbidden.CheckMouseButtonPassthrough==NativeInput)
    _G.PTTestOtherCanvasPin=nil
    assert(nativeWaypoint.CheckMouseButtonPassthrough==NativeInput and map.pinPools.WaypointLocationPinTemplate.AddObject==add)
    map.pinPools.WaypointLocationPinTemplate=nil
    map.pinPools.first=nil
    Maps:ClearExtraZoom(); Maps.db.extendedZoom=true
    scroll.overview='extended-test'; scroll.currentScale=2
    Wheel(1)
    assert(scroll.currentScale==2.5 and Maps.zoomDiagnostics.reason=='applied',
        'guarded Forever extended zoom remains available in combat')
    combat=false
    Maps.pinInputEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(inputs==5 and Maps.pinInputGuard:PendingCount()==0)
    -- Questie/HBD retains its high-water marker count after icons are hidden.
    -- Dirtying each marker must not rescan that entire inactive pool.
    local visits=0
    local cached={}
    for i=1,2000 do cached[i]={CheckMouseButtonPassthrough=NativeInput,GetMap=pin.GetMap} end
    local function CachedPins()
        local i=0
        return function() i=i+1; if cached[i] then visits=visits+1; return cached[i] end end
    end
    local largePool={EnumerateInactive=CachedPins,resetFunc=function() end}
    map.pinPools.questie=largePool
    scroll:MarkCanvasDirty()
    assert(visits==2000,'discovering a pool guards existing cached markers once')
    for i=1,2000 do scroll:MarkCanvasDirty() end
    assert(visits==2000,'hidden Questie markers must not be rescanned for every dirty pin')
    local nextPin={CheckMouseButtonPassthrough=NativeInput,GetMap=pin.GetMap}
    combat=true
    largePool:resetFunc(nextPin,true)
    nextPin:CheckMouseButtonPassthrough('RightButton')
    assert(inputs==5 and Maps.pinInputGuard:PendingCount()==1,
        'a fresh legacy-pool object is guarded before first acquisition in combat')
    combat=false; Maps.pinInputEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(inputs==6)
    local modern={AddObject=function() end,EnumerateInactive=CachedPins}
    map.pinPools.modern=modern; scroll:MarkCanvasDirty()
    local baseline=visits
    local newer={CheckMouseButtonPassthrough=NativeInput,GetMap=pin.GetMap}
    combat=true; modern:AddObject(newer); newer:CheckMouseButtonPassthrough('RightButton')
    assert(inputs==6 and Maps.pinInputGuard:PendingCount()==1)
    for i=1,100 do scroll:MarkCanvasDirty() end
    assert(visits==baseline,'modern pools also avoid repeated cached marker scans')
    combat=false; Maps.pinInputEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(inputs==7)
    -- A foreign addon can replace a pool callback after installation.
    largePool.resetFunc=function() end
    scroll:MarkCanvasDirty()
    local replacement={CheckMouseButtonPassthrough=NativeInput,GetMap=pin.GetMap}
    combat=true; largePool:resetFunc(replacement,true); replacement:CheckMouseButtonPassthrough('RightButton')
    assert(inputs==7 and Maps.pinInputGuard:PendingCount()==1)
    combat=false; Maps.pinInputEvents.scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
    assert(inputs==8)
    CheckTemplates()
    map.pinPools.questie=nil; map.pinPools.modern=nil
    print('PASS: cached Questie-style pools stay linear while first combat acquisitions remain guarded.')
    Maps:UpdateOptions()
    assert(Maps.optionsUI.checks.extendedZoom.checked==true)
    scroll.overview=nil
    _G.PTTestQuestPinMixin=nil
    print('PASS: Forever marker input deferral integrates with combat zoom and replays after combat.')
end

if not era then
    Maps.db.customFrame=true; Maps.db.resizable=true
    map.maximized=false; map.protected=nil; scroll.protected=nil
    map.minimizedWidth=702
    Maps.windowDB.scale=.8
    map.QuestLog:Hide(); Maps:Refresh()
    assert(map:GetWidth()==702)
    combat=true
    assert(Maps:CanChangeWindow(),'guarded unprotected Forever layouts remain editable in combat')
    for i=1,3 do
        map.QuestLog:Show(); map:UpdateSpacerFrameAnchoring()
        assert(map:GetWidth()==1035 and scroll.points[1][4]==4 and scroll.points[2][4]==-337,
            'expanded combat sidebar must not keep the collapsed canvas snapshot')
        assert(math.abs(map:GetHeight()-Maps:GetCustomFrameHeight(1035))<.00001)
        Maps:RestoreCombatWindow()
        assert(map:GetWidth()==1035,'combat restoration must not undo the new layout')
        map.QuestLog:Hide(); map:UpdateSpacerFrameAnchoring()
        assert(map:GetWidth()==702 and scroll.points[2][4]==-4)
    end
    map.QuestLog:Show(); map:UpdateSpacerFrameAnchoring()
    Maps.windowDB.scale=1.2; Maps:ApplyWindow()
    assert(map:GetWidth()==1035 and math.abs(WindowFactor()-1.2)<.00001)
    combat=false; Event('PLAYER_REGEN_ENABLED')
    assert(map:GetWidth()==1035 and math.abs(WindowFactor()-1.2)<.00001)
    -- Simulate Blizzard recreating the initial window at a different width.
    map:SetWidth(702); map:SetScale(1)
    Maps:ApplyWindow()
    assert(map:GetWidth()==1035 and math.abs(WindowFactor()-1.2)<.00001,
        'the saved scale must produce the same outer size after reopening/reloading')
    local builds=nativeZoomBuilds
    Maps:QueueForeverViewportRefresh(); Maps:QueueForeverViewportRefresh()
    assert(nativeZoomBuilds==builds,'unchanged presentation must not repeatedly reset zoom')
    combat=true; map.protected=true
    assert(not Maps:CanChangeWindow(),'actual protected frames still block layout changes')
    combat=false; map.protected=nil
    print('PASS: Forever sidebar toggles and resizing stay coherent through combat and saved-scale restoration.')
end

-- Terrain is an optional image layer, never a new navigation/input handler.
do
    combat=false; map.protected=nil; scroll.protected=nil
    Maps.db.customFrame=true; map.maximized=false
    local getMapID=map.GetMapID
    map.GetMapID=function() return 1453 end
    local oldLevels,oldScale=scroll.zoomLevels,scroll.currentScale
    local oldManager=map.GetPinFrameLevelsManager
    local explorationLevel=25
    map.GetPinFrameLevelsManager=function() return {
        GetValidFrameLevel=function(_,kind)
            assert(kind=='PIN_FRAME_LEVEL_MAP_EXPLORATION'); return explorationLevel
        end,
    } end
    scroll.zoomLevels={{scale=1,layerIndex=1},{scale=2.14,layerIndex=1}}
    scroll.currentScale=1
    local tooltipText=Maps.mapActions["PatchToolsMaps.quick"].options.tooltip()
    assert(tooltipText:match("^[^\n]+")==(GetLocale()=="deDE" and "Karten-Schnellmenü" or "Map quick menu"))
    assert(Maps.db.terrainPrototype~=true,'prototype must be opt-in')
    Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown())
    Maps.db.terrainPrototype=true
    Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown())
    scroll.currentScale=2.14
    Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown(),'native maximum keeps all parchment labels')
    scroll.currentScale=2.14*1.25
    Maps:RefreshTerrain(); assert(Maps.terrainFrame:IsShown())
    assert(math.abs(Maps.terrainFrame:GetAlpha()-.5)<.000001,'fade gradually above native maximum')
    scroll.currentScale=2.14*1.5
    Maps:RefreshTerrain(); assert(Maps.terrainFrame:GetAlpha()==1)
    assert(Maps.terrainFrame:GetFrameLevel()==26,'terrain must be above explored parchment pins')
    assert(#Maps.terrainTextures>0 and #Maps.terrainTextures<=30)
    local expected=Maps.terrainCatalog[era and 'era' or 'forever'].maps[1453]
    assert(Maps:TerrainAvailable()==expected)
    for _,texture in ipairs(Maps.terrainTextures) do
        assert(texture.texture>0)
        assert(texture:GetWidth()>0 and texture:GetHeight()>0)
    end
    local count=#Maps.terrainTextures
    Maps:RefreshTerrain(); assert(#Maps.terrainTextures==count,'reuse pooled textures')
    combat=true; Maps:RefreshTerrain(); assert(Maps.terrainFrame:IsShown())
    assert(scroll.currentScale==2.14*1.5 and #scroll.zoomLevels==2,'terrain must not write zoom state')
    combat=false
    explorationLevel=40
    Maps:SetTerrainMode('always'); scroll.currentScale=1; Maps:RefreshTerrain()
    assert(Maps.terrainFrame:IsShown() and Maps.terrainFrame:GetAlpha()==1,'always mode works at fit zoom')
    Maps:SetTerrainMode('off'); Maps:RefreshTerrain()
    assert(not Maps.terrainFrame:IsShown(),'off hides the detail layer')
    Maps:SetTerrainMode('zoom'); Maps.db.terrainStart=1.5
    scroll.currentScale=2.14*1.5; Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown())
    scroll.currentScale=2.14*1.75; Maps:RefreshTerrain(); assert(math.abs(Maps.terrainFrame:GetAlpha()-.5)<.000001)
    local ui=Maps.optionsUI
    ui.detailTab.scripts.OnClick(); assert(ui.detail:IsShown() and not ui.general:IsShown())
    local entries=OpenDropdown(ui.terrain); assert(#entries==3)
    entries[3].func(); assert(Maps:GetTerrainMode()=='always')
    entries[1].func(); assert(Maps:GetTerrainMode()=='off')
    entries[2].func(); assert(Maps:GetTerrainMode()=='zoom')
    ui.terrainStart.scripts.OnValueChanged(ui.terrainStart,125)
    assert(Maps.db.terrainStart==1.25,'threshold control persists its selected percentage')
    ui.generalTab.scripts.OnClick(); assert(ui.general:IsShown() and not ui.detail:IsShown())
    Maps.db.terrainStart=nil; Maps.db.terrainMode=nil; scroll.currentScale=2.14*1.5
    local catalog=Maps.terrainCatalog[era and 'era' or 'forever'].maps
    assert(catalog[1455].interior and catalog[1458].interior,'interior cities use WMO maps in both clients')
    local mapCount=0
    for id,data in pairs(catalog) do
        mapCount=mapCount+1
        local plan=Maps.TerrainGeometry.Plan(data.tiles,data.bounds,1002,668)
        assert(#plan>0,'every supported map needs visible terrain tiles')
        local seen={}
        for _,tile in ipairs(plan) do
            assert(not seen[tile.id],'no duplicate terrain tile'); seen[tile.id]=true
            assert(tile.quad or (tile.x>=-.00001 and tile.y>=-.00001 and tile.x+tile.width<=1002.00001
                and tile.y+tile.height<=668.00001),'tiles stay clipped inside map boundaries')
        end
        map.GetMapID=function() return id end
        Maps:RefreshTerrain()
        assert(Maps.terrainBackground:IsShown()==(data.interior==true))
        assert(Maps.terrainFrame.clipsChildren,'rotated interior tiles must be clipped at the map boundary')
        local activeTexture=Maps.terrainTextures[1]
        assert(activeTexture.vertexOffsets and #activeTexture.vertexOffsets==4)
        if not data.interior then
            for _,offset in ipairs(activeTexture.vertexOffsets) do
                assert(offset[1]==0 and offset[2]==0,'switching outside must clear the previous interior rotation')
            end
        end
        assert(Maps.terrainFrame:IsShown() and Maps:TerrainAvailable().tiles[1], 'additional test zones have terrain')
        assert(Maps.terrainFrame:GetFrameLevel()==41,'follow native exploration level after map changes')
        assert(Maps.terrainLayoutKey:find(tostring(Maps:TerrainAvailable()),1,true),'rebuild geometry when changing zones')
    end
    assert(mapCount>=40 and catalog[1454] and catalog[1457] and catalog[1439],'both continents and capitals are covered')
    assert((catalog[2521]~=nil)==not era and (catalog[2665]~=nil)==not era,'Zephras terrain is Forever-specific')
    for _,id in ipairs({2482,2524,2548,2652}) do
        assert((catalog[id]~=nil)==not era,'all additional Forever zones need their own terrain coverage: '..id)
    end
    map.GetMapID=function() return 947 end
    Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown(),'unsupported world map stays native')
    map.GetMapID=function() return 1453 end
    Maps.db.terrainPrototype=false
    Maps:RefreshTerrain(); assert(not Maps.terrainFrame:IsShown())
    scroll.zoomLevels,scroll.currentScale=oldLevels,oldScale
    map.GetMapID=getMapID
    map.GetPinFrameLevelsManager=oldManager
    print('PASS: opt-in terrain across mainland maps, per-client bounds, gradual fade above native maximum and native input isolation.')
end

do
    local getMapID,setMapID,unitPosition=map.GetMapID,map.SetMapID,UnitPosition
    local mouseDown,facing,tooltip=IsMouseButtonDown,GetPlayerFacing,GameTooltip
    IsMouseButtonDown=function() return true end
    GetPlayerFacing=function() return math.pi/2 end
    GameTooltip={SetOwner=function() end,Show=function() end,Hide=function() end,
        SetText=function(_,text,r,g,b,alpha,wrap)
            assert(type(alpha)=='number' and alpha==1 and wrap==true,'tooltip alpha and wrap must occupy separate arguments')
        end}
    map.GetMapID=function() return 1455 end
    map.SetMapID=function() error('place browsing must not alter native map IDs') end
    map.maximized=false; Maps.db.customFrame=true; map:Show()
    local nativeScale=scroll.currentScale
    Maps:UpdatePlaceAnchor()
    local layer=C_Map.GetMapArtLayers(1455)[1]
    assert(Maps.placeAnchor:IsShown()==not era)
    assert(not Maps:OpenPlace('oldIronforge'))
    local view=Maps.placeView
    view.viewport:SetSize(600,400)
    assert(not Maps:OpenPlace(3065) and not Maps:OpenPlace(34))
    assert(not rawget(Maps.placesDropdown,"dropdownInitialize"))
    ToggleDropDownMenu=function() end
    Maps.mapActions["PatchToolsMaps.quick"].options.onClick()
    local quick=OpenDropdown(Maps.placesDropdown)
    assert(#quick==10 and quick[10].text==Maps:T("TRACE_EXPORT"))
    quick[10].func()
    assert(Maps.traceWindow.url:GetText()=="https://reports.taskwolf.de/")
    assert(Maps.traceWindow:IsShown() and Maps.traceWindow.done:IsShown() and Maps.db.mapStats)
    Maps.traceWindow:Hide()
    UnitPosition=function() return 0,0,0,3065 end
    assert(not Maps:GetPlayerPlaceID())
    AtlasMaps={CF_HallofThanes={Module="Atlas_ClassicWoW",{"Test boss",3493}},
        CL_TheStockade={Module="Atlas_ClassicWoW"},CL_Gnomeregan={Module="Atlas_ClassicWoW"},
        CL_TheDeadmines={Module="Atlas_ClassicWoW"},CL_OnyxiasLair={Module="Atlas_ClassicWoW"},
        CL_WailingCaverns={Module="Atlas_ClassicWoW"},
        [era and "CL_RagefireChasm" or "CF_RagefireChasm"]={Module="Atlas_ClassicWoW"}}
    AtlasMaps_NPC_DB={CF_HallofThanes={{1,3493,252,382}}}
    if not era then
        local entry=Maps.placeAnchor.points[1]
        assert(math.abs(entry[4]-layer.layerWidth*.440)<.00001 and math.abs(entry[5]+layer.layerHeight*.519)<.00001)
        assert(Maps.placeAnchor.entranceKind=='dungeon')
        Maps.placeAnchor.scripts.OnEnter(); Maps.placeAnchor.scripts.OnLeave()
        Maps.placeAnchor.scripts.OnClick()
        assert(view.placeID==3065 and view:IsShown())
        assert(view.textures[1].texture:find("CF_HallofThanes") and not view.player:IsShown())
        assert(view.atlasPins[1].label=="Test boss" and view.atlasPins[1]:IsShown())
        assert(Maps:GetPlayerPlaceID()==3065)
        Maps:ClosePlace()
    end
    local savedAtlas,savedATT,savedAdd=Atlas,AllTheThings,GameTooltip.AddLine
    GameTooltip.AddLine=function() end
    local searched
    AllTheThings={SearchForField=function(field,id)
        assert(field=="npcID")
        searched=id
        return {{npcID=id,questID=9,g={{itemID=12}}},{npcID=id,g={{itemID=2280},{itemID=2280},{itemID=3640},{itemID=42,cost={}}}}}
    end}
    if not era then
        AtlasMaps.CF_HallofThanes[1]={" 2) Test localized boss",3494}
        AtlasMaps.CF_HallofThanes[2]={" 1') Test NPC",10002}
        AtlasMaps.CF_HallofThanes[3]={" 1) Test boss",3493}
        AtlasMaps.CF_HallofThanes[4]={" A) Entrance",10001}
        AtlasMaps_NPC_DB.CF_HallofThanes={{2,3494,252,318},{"1'",10002,188,378},{1,3493,252,382},{"A",10001,251,478}}
        assert(Maps:OpenPlace(3065))
        local pin=view.atlasPins[1]
        local anchor,parent,origin,px,py=pin:GetPoint(1)
        assert(anchor=="CENTER" and parent==view.canvas and origin=="TOPLEFT")
        assert(px==167+256*668/512 and py==-325.5*668/512)
        assert(pin:GetWidth()==16*668/512 and pin:GetHeight()==pin:GetWidth())
        local _,_,_,nx,ny=view.atlasPins[2]:GetPoint(1)
        assert(nx==167+194*668/512 and ny==-384*668/512)
        local _,_,_,bx,by=view.atlasPins[3]:GetPoint(1)
        local _,_,_,ax,ay=view.atlasPins[4]:GetPoint(1)
        assert(bx==px and ax==px and by==-389.5*668/512 and ay==-485.5*668/512)
        view.atlasPins[1].scripts.OnClick()
        assert(searched==261311 and view.bossLoot:IsShown())
        AtlasMaps.CF_Gnomeregan={Module="Atlas_ClassicWoW",{" 1) Test",10003}}
        AtlasMaps_NPC_DB.CF_Gnomeregan={{"1",10003,491,221}}
        assert(Maps:OpenPlace(90))
        local function checkCenter(dx,dy)
            local _,_,_,gx,gy=view.atlasPins[1]:GetPoint(1)
            assert(gx==167+(491+dx)*668/512 and gy==-(221+dy)*668/512)
        end
        checkCenter(3.5,4.5)
        AtlasMaps.CF_Gnomeregan.DynamicMarkers=true
        assert(Maps:OpenPlace(90))
        checkCenter(6,6)
        AtlasMaps.CF_Gnomeregan,AtlasMaps_NPC_DB.CF_Gnomeregan=nil,nil
    end
    local key=era and "CL_TheStockade" or "CF_TheStockade"
    local oldStock=AtlasMaps.CL_TheStockade
    AtlasMaps[key]={Module="Atlas_ClassicWoW",ZoneName={"Stockades"},LevelRange="22-32",PlayerLimit={5},
        {"|cffffffff 2) Kam Deepfury",10003},{" A) Exit",10001}}
    AtlasMaps_NPC_DB[key]={{2,10003,200,250},{2,999,240,250}}
    assert(Maps:OpenPlace(34) and view.data.atlasKey==key and view.legend:IsShown())
    view.legend.rows[1].scripts.OnEnter()
    assert(view.atlasPins[1].glow:IsShown() and view.atlasPins[2].glow:IsShown())
    view.legend.rows[1].scripts.OnLeave()
    assert(not view.atlasPins[1].glow:IsShown())
    view.atlasPins[1].scripts.OnEnter()
    assert(view.legend.rows[1].glow:IsShown())
    view.atlasPins[1].scripts.OnLeave()
    view.legendButton.scripts.OnClick(); assert(not view.legend:IsShown())
    view.legendButton.scripts.OnClick(); assert(view.legend:IsShown())
    searched=nil
    combat=true; view.atlasPins[2].scripts.OnClick(); assert(not searched); combat=false
    view.legend.rows[1].scripts.OnClick()
    do
        local panel=view.bossLoot
        assert(searched==1666 and panel:IsShown() and #panel.rows==2)
        assert(panel.rows[1].item==2280 and panel.rows[2].item==3640)
        assert(panel.link=="https://www.wowhead.com/"..(era and "classic" or "forever").."/npc=1666")
        do
            local old={C_Item,GetItemInfo,SetItemRef,IsShiftKeyDown,ChatFrameUtil,ChatEdit_GetActiveWindow,ChatFrame_OpenChat}
            local link="|cff0070dd|Hitem:2280:0:0:0|h[Kam]|h|r"
            local shift,box,opened,tooltip,requested
            local function item(id) if id==2280 then return "Kam",link end end
            local function active() return box end
            local function open(text) opened=text end
            IsShiftKeyDown=function() return shift end
            SetItemRef=function(...) tooltip={...} end
            if era then
                C_Item,ChatFrameUtil=nil,nil
                GetItemInfo,ChatEdit_GetActiveWindow,ChatFrame_OpenChat=item,active,open
            else
                C_Item={GetItemInfo=item,RequestLoadItemDataByID=function(id) requested=id end}
                ChatFrameUtil={GetActiveWindow=active,OpenChat=open}
            end
            local click=panel.rows[1].scripts.OnClick
            click(panel.rows[1],"LeftButton")
            assert(tooltip[1]=="item:2280:0:0:0" and tooltip[2]==link and tooltip[3]=="LeftButton")
            tooltip=nil; shift=true
            click(panel.rows[1],"LeftButton"); assert(opened==link and not tooltip)
            opened=nil
            box={text="draft ",Insert=function(self,s) self.text=self.text..s end,SetFocus=function(self) self.focus=true end}
            click(panel.rows[1],"LeftButton")
            assert(box.text=="draft "..link and box.focus and not opened)
            click(panel.rows[2],"LeftButton")
            assert(not tooltip and not opened and box.text=="draft "..link and (era or requested==3640))
            shift=false
            click(panel.rows[2],"LeftButton"); assert(tooltip[1]=="item:3640")
            C_Item,GetItemInfo,SetItemRef,IsShiftKeyDown,ChatFrameUtil,ChatEdit_GetActiveWindow,ChatFrame_OpenChat=unpack(old,1,7)
        end
        local att=AllTheThings
        AllTheThings=nil
        view.atlasPins[1].scripts.OnClick()
        assert(not panel.rows[1]:IsShown() and panel.status:GetText()==Maps:T("ATT_DISABLED"))
        AllTheThings={SearchForField=function() return {} end}
        view.atlasPins[1].scripts.OnClick()
        assert(panel.status:GetText()==Maps:T("ATT_EMPTY") and panel.url:IsShown())
        AllTheThings.SearchForField=function() error("cache unavailable") end
        view.atlasPins[1].scripts.OnClick()
        assert(panel.status:GetText()==Maps:T("ATT_ERROR"))
        AllTheThings=att
        for marker,id in ipairs({1696,1666,1717,1716,1663,1720}) do
            AtlasMaps[key][1]={marker..") Lokaler Name",10001+marker}
            AtlasMaps_NPC_DB[key]={{marker,10001+marker,200,250}}
            Maps:FillAtlasPanel(view,key)
            assert(not panel:IsShown())
            view.atlasPins[1].scripts.OnClick()
            assert(searched==id and panel.rows[1]:IsShown())
        end
    end
    ATLAS_DDL_CONTINENT,ATLAS_DDL_CONTINENT_EASTERN,ATLAS_DDL_CONTINENT_KALIMDOR="land","east","west"
    Atlas={dropdowns={DropDownLayouts={land={east={key}}}}}
    Maps:OpenAtlasBrowser()
    local browser=Maps.atlasBrowser
    browser.landButton.scripts.OnClick(); browser.sizeButton.scripts.OnClick()
    assert(browser.rows[1].key==key and not browser.rows[2]:IsShown())
    browser.levelButton.scripts.OnClick(); assert(not browser.rows[1]:IsShown())
    browser.levelButton.scripts.OnClick(); assert(browser.rows[1]:IsShown())
    browser.rows[1].scripts.OnClick(); assert(not browser:IsShown() and view.data.atlasKey==key)
    browser.land,browser.size,browser.level=0,0,0
    AtlasMaps[key]=nil; AtlasMaps.CL_TheStockade=oldStock; AtlasMaps_NPC_DB[key]=nil
    Atlas,AllTheThings,GameTooltip.AddLine=savedAtlas,savedATT,savedAdd
    Maps:ClosePlace()
    print("PASS Atlas filters, two-way hover, variant selection, ambiguous loot, combat and legend toggle")
    local previousAPI=C_AddOns
    C_AddOns={GetAddOnMetadata=function() return "1115649" end}
    assert(Maps:OpenPlace(34))
    assert(view.textures[1].texture==[[Interface\AddOns\Atlas\Images\Atlas_ClassicWoW\CL_TheStockade]])
    local rage=AtlasMaps.CF_RagefireChasm
    AtlasMaps.CF_RagefireChasm=nil
    AtlasMaps.CL_RagefireChasm={Module="Atlas_ClassicWoW"}
    assert(Maps:OpenPlace(389)==era)
    AtlasMaps.CF_RagefireChasm=rage
    C_AddOns=previousAPI
    assert(Maps:OpenPlace(34))
    assert(view.textures[1].texture==[[Interface\AddOns\Atlas_ClassicWoW\Images\CL_TheStockade]])
    assert(view.textures[1]:GetWidth()==668 and view.textures[1]:GetHeight()==668)
    assert(not view.atlasPins[1] or not view.atlasPins[1]:IsShown())
    UnitPosition=function() return 0,0,0,34 end
    Maps:LayoutPlaceView(); assert(not view.player:IsShown())
    assert(Maps:BuildPlaceStatus():find('; world=34',1,true))
    do
        local orig,secret=UnitPosition,issecretvalue
        local best,pos=C_Map.GetBestMapForUnit,C_Map.GetPlayerMapPosition
        local restricted={}
        issecretvalue=function(v) return v==restricted end
        UnitPosition=function(u) assert(u=="player"); return nil,nil,nil,34 end
        C_Map.GetBestMapForUnit=function(u) assert(u=="player"); return 947 end
        local x,y=0,0
        C_Map.GetPlayerMapPosition=function(id,u)
            assert(id==947 and u=="player")
            return {GetXY=function() return x,y end}
        end
        assert(Maps:BuildPlaceStatus():find("world=34; uiMap=947; playerXY=unavailable",1,true))
        x,y=restricted,restricted
        assert(Maps:BuildPlaceStatus():find("playerXY=restricted",1,true))
        x,y=.25,.75
        assert(Maps:BuildPlaceStatus():find("playerXY=0.25000,0.75000",1,true))
        local mini=C_Minimap
        C_Map.GetBestMapForUnit=function() return nil end
        C_Minimap={GetUiMapID=function() return 947 end}
        assert(Maps:BuildPlaceStatus():find("uiMap=unavailable; miniMap=947; miniXY=0.25000,0.75000",1,true))
        x=.32
        assert(Maps:BuildPlaceStatus():find("miniXY=0.32000,0.75000",1,true))
        x=restricted
        assert(Maps:BuildPlaceStatus():find("miniXY=restricted",1,true))
        C_Minimap.GetUiMapID=function() return nil end
        assert(Maps:BuildPlaceStatus():find("miniMap=unavailable",1,true))
        C_Minimap.GetUiMapID=function() return restricted end
        assert(Maps:BuildPlaceStatus():find("miniMap=restricted",1,true))
        C_Minimap.GetUiMapID=function() error("unsupported") end
        assert(Maps:BuildPlaceStatus():find("miniMap=error",1,true))
        C_Minimap=nil
        assert(Maps:BuildPlaceStatus():find("miniMap=unsupported",1,true))
        C_Minimap=mini
        UnitPosition,issecretvalue=orig,secret
        C_Map.GetBestMapForUnit,C_Map.GetPlayerMapPosition=best,pos
    end
    view.scripts.OnMouseWheel(nil,1); assert(view.zoom==1.25 and scroll.currentScale==nativeScale)
    local oldX,oldY=cursorX,cursorY
    view.scripts.OnMouseDown(nil,'LeftButton'); cursorX=cursorX+20; cursorY=cursorY-10
    view.scripts.OnUpdate(nil,.1); view.scripts.OnMouseUp()
    assert(math.abs(view.panX)<=20.00001 and math.abs(view.panY)<=10.00001,'drag respects the visible image limits')
    cursorX,cursorY=oldX,oldY
    view.fit.scripts.OnClick(); assert(view.zoom==1 and view.panX==0 and view.panY==0)
    for i=1,100 do view.scripts.OnMouseWheel(nil,1) end
    assert(view.zoom==view.maxZoom,'the instance must have a bounded useful zoom')
    view.panX,view.panY=1000000,-1000000; Maps:LayoutPlaceView()
    assert(view.panX>0 and view.panX<=900 and view.panY<0 and view.panY>=-600,'panning stops at the actual image edges')
    assert(not view.player:IsShown())
    for i=1,100 do view.scripts.OnMouseWheel(nil,-1) end
    assert(view.zoom==1 and math.abs(view.panX)<.00001 and math.abs(view.panY)<.00001,
        'zooming out after a large drag must recover the centered whole map')
    view.viewport.GetCenter=function() return 300,200 end
    cursorX,cursorY=330,180
    view.zoom=2; Maps:LayoutPlaceView()
    local focusX=(30-view.panX)/view.canvas:GetScale()
    local focusY=(-20-view.panY)/view.canvas:GetScale()
    view.scripts.OnMouseWheel(nil,1)
    assert(math.abs((30-view.panX)/view.canvas:GetScale()-focusX)<.00001
        and math.abs((-20-view.panY)/view.canvas:GetScale()-focusY)<.00001,
        'zoom preserves the map point under the cursor when away from the bounds')
    view.viewport.GetCenter=nil; cursorX,cursorY=oldX,oldY
    view.fit.scripts.OnClick()
    view.scripts.OnMouseWheel(nil,1); view.scripts.OnMouseDown(nil,'LeftButton')
    view.fit.scripts.OnClick(); assert(not rawget(view,'drag') and view.zoom==1 and view.panX==0 and view.panY==0,
        'fit cancels an active drag instead of letting the next update undo it')
    view.scripts.OnMouseDown(nil,'LeftButton'); IsMouseButtonDown=function() return false end
    view.scripts.OnUpdate(nil,.1); assert(not rawget(view,'drag'),'releasing the mouse outside the view ends the drag')
    IsMouseButtonDown=function() return true end
    view.scripts.OnMouseDown(nil,'RightButton'); assert(not view:IsShown())
    UIDROPDOWNMENU_MENU_VALUE="instances"
    dropdownItems={}
    Maps.placesDropdown.dropdownInitialize(Maps.placesDropdown,2)
    assert(#dropdownItems==(era and 7 or 8))
    local browse=table.remove(dropdownItems,1)
    browse.func(); assert(Maps.atlasBrowser:IsShown())
    for _,item in ipairs(dropdownItems) do
        item.func()
        assert(view:IsShown() and view.placeID==item.value)
        UnitPosition=function() return 0,0,0,item.value end
        assert(Maps:GetPlayerPlaceID()==item.value)
        Maps:LayoutPlaceView()
        assert(not view.player:IsShown() and view.data.atlasKey)
    end
    Maps:ClosePlace()
    UnitPosition=function() return 0,0,0,0 end
    UIDROPDOWNMENU_MENU_VALUE=nil
    map.GetMapID=function() return 1453 end
    Maps:UpdatePlaceAnchor()
    assert(Maps.dungeonPins[34]:IsShown())
    do
        local pin,station=Maps.dungeonPins[34],Maps.tramEntrances[1]
        local manager,previous=map.GetPinFrameLevelsManager,scroll.currentScale
        map.GetPinFrameLevelsManager=function() return {
            GetValidFrameLevel=function(_,kind)
                assert(kind=="PIN_FRAME_LEVEL_MAP_EXPLORATION")
                return 2000
            end,
        } end
        Maps:UpdatePlaceAnchor()
        assert(pin:GetFrameLevel()==2002 and station:GetFrameLevel()==2002)
        local point=pin.points[1]
        for _,scale in ipairs({.65,4.7,1.3}) do
            scroll.currentScale=scale
            map:OnCanvasScaleChanged()
            assert(math.abs(pin:GetWidth()*scale-36)<.00001)
            assert(math.abs(station:GetWidth()*scale-32)<.00001)
            assert(pin.points[1]==point,'scale changes must not reproject the entrance')
        end
        scroll.currentScale=2
        Maps.placesDriver.scripts.OnUpdate(nil,.001)
        assert(pin:GetWidth()==18 and station:GetWidth()==16)
        map:Hide()
        assert(not pin:IsShown() and not station:IsShown())
        map:Show()
        assert(pin:IsShown() and math.abs(pin:GetWidth()*scroll:GetCanvasScale()-36)<.00001)
        scroll.currentScale=0
        Maps:UpdatePlaceAnchor()
        assert(not pin:IsShown() and not station:IsShown())
        map.GetPinFrameLevelsManager,scroll.currentScale=manager,previous
        Maps:UpdatePlaceAnchor()
    end
    local door=Maps.dungeonPins[34].points[1]
    local art=C_Map.GetMapArtLayers(1453)[1]
    local x,y=door[4]/art.layerWidth,-door[5]/art.layerHeight
    local expectedX,expectedY=era and .406 or .511,era and .564 or .680
    assert(math.abs(x-expectedX)<.003 and math.abs(y-expectedY)<.003,"Stockade canal approach")
    Maps.dungeonPins[34].scripts.OnClick()
    assert(view.placeID==34 and view:IsShown())
    Maps:ClosePlace()
    map.GetMapID=function() return 1455 end
    Maps:UpdatePlaceAnchor()
    assert(not Maps.dungeonPins[34]:IsShown())
    for _,entry in ipairs({{1436,36,.426,.718},{1426,90,.24,.40}}) do
        map.GetMapID=function() return entry[1] end
        Maps:UpdatePlaceAnchor()
        local pin=Maps.dungeonPins[entry[2]]
        local point=pin.points[1]
        assert(pin:IsShown() and pin.entranceKind=="dungeon")
        assert(point[4]==entry[3]*art.layerWidth and point[5]==-entry[4]*art.layerHeight)
    end
    do
        local oldID,oldSet,oldControl,oldTom=map.GetMapID,map.SetMapID,IsControlKeyDown,TomTom
        local oldTooltip=GameTooltip
        local zone,clicked,waypoint,control=1426
        map.GetMapID=function() return zone end
        map.SetMapID=function(_,target) clicked=target end
        IsControlKeyDown=function() return control end
        TomTom={AddWaypoint=function(_,id,x,y,options) return {id,x,y,options.title} end,
            SetCrazyArrow=function(_,point) waypoint=point end}
        local function Find(from,to)
            zone=from
            Maps:UpdatePlaceAnchor()
            for _,pin in ipairs(Maps.crossingPins) do
                if pin:IsShown() and pin.route.to==to then return pin end
            end
        end
        local oldInfo=C_Map.GetMapInfo
        C_Map.GetMapInfo=function(id) return {mapID=id,name="Zone "..id} end
        local drop=assert(Find(1426,1437))
        assert(drop.route.note=="DROP" and drop.icon.vertexColor[2]<.3)
        assert(math.abs(drop:GetWidth()*scroll:GetCanvasScale()-18)<.001)
        local warning
        GameTooltip={SetOwner=function() end,SetText=function() end,Show=function() end,Hide=function() end,
            AddLine=function(_,line) if line==Maps:T("CROSS_DROP") then warning=true end end}
        drop.scripts.OnEnter(drop); assert(warning)
        control=false
        drop.scripts.OnClick(drop,"RightButton")
        assert(not waypoint and not clicked)
        control=true
        drop.scripts.OnClick(drop,"RightButton")
        assert(not clicked)
        assert(waypoint[1]==1426 and waypoint[2]==.306 and waypoint[3]==.346)
        assert(waypoint[4]:find(Maps:T("CROSS_DANGER"),1,true))
        control=false; waypoint=nil
        control=true; drop.scripts.OnMouseDown(drop,"RightButton")
        control=false; drop.scripts.OnClick(drop,"LeftButton")
        assert(waypoint and not clicked); waypoint=nil
        combat=true; drop.scripts.OnClick(drop,"LeftButton"); assert(not clicked and not waypoint)
        combat=false; drop.scripts.OnClick(drop,"LeftButton"); assert(clicked==1437 and not waypoint)
        assert(not Find(1437,1426) and not drop:IsShown())
        local bridge=assert(Find(1429,1436))
        assert(bridge.icon.vertexColor[2]>.7)
        control=true; bridge.scripts.OnClick(bridge,"RightButton")
        assert(waypoint[1]==1429 and waypoint[2]==.211 and waypoint[3]==.797)
        assert(Find(1436,1429) and Find(1432,1437))
        assert((Find(1433,2548)~=nil)==not era)
        assert(Find(1433,1429).route.y==(era and .732 or .712))
        assert(not Find(1415,1437))
        assert(quick[5].text==Maps:T("CROSSINGS"))
        quick[5].func(); assert(not Find(1426,1437))
        quick[5].func(); assert(Find(1426,1437))
        GameTooltip=oldTooltip
        C_Map.GetMapInfo=oldInfo
        map.GetMapID,map.SetMapID,IsControlKeyDown,TomTom=oldID,oldSet,oldControl,oldTom
    end
    Maps.dungeonPins[90].scripts.OnClick()
    assert(view:IsShown() and view.placeID==90 and not Maps:OpenPlace("gnomerApproach"))
    Maps:ClosePlace()
    UnitPosition=function() return 0,0,0,0 end
    map.GetMapID=function() return 1455 end
    Maps:UpdatePlaceAnchor()
    local entries=OpenDropdown(Maps.placesDropdown); assert(#entries==11 and entries[10].hasArrow)
    entries[9].func(); assert(view:IsShown() and view.placeID=='tram' and not view.player:IsShown())
    assert(not view.gnomerPortals[1]:IsShown() and not view.gnomerPortals[2]:IsShown())
    -- Raw tram XY needs a quarter-turn into the vertical WMO preview.
    UnitPosition=function() return 34.1,-10.1,0,369 end
    assert(Maps:GetPlayerPlaceID()=='tram')
    Maps:LayoutPlaceView(); assert(view.player:IsShown())
    local tb=view.data.bounds
    local point=view.player.points[1]
    assert(math.abs(point[4]-(tb.west-34.1)/(tb.west-tb.east)*1002)<.00001)
    assert(math.abs(point[5]+(tb.north-10.1)/(tb.north-tb.south)*668)<.00001)
    assert(math.abs(view.player.rotation-math.pi)<.00001,'heading follows the same quarter turn as the position')
    UnitPosition=function() return -30.6,-10.2,0,369 end
    Maps:LayoutPlaceView()
    assert(view.player.points[1][4]>point[4],'moving along world X moves across the station')
    UnitPosition=function() return nil,nil,nil,369 end
    Maps:LayoutPlaceView(); assert(not view.player:IsShown(),'missing coordinates never leave a stale player marker')
    UnitPosition=function() return 0,0,0,0 end
    view.panX=1000000; Maps:LayoutPlaceView()
    assert(math.abs(view.panX)<.00001,'a narrow tram overview cannot be dragged sideways into empty padding')
    for i=1,100 do view.scripts.OnMouseWheel(nil,1) end
    assert(view.zoom==16,'tram zoom supports its long route but is still capped')
    view.fit.scripts.OnClick()
    combat=true; view.scripts.OnMouseWheel(nil,1); assert(view.zoom==1.25)
    assert(scroll.currentScale==nativeScale,'place zoom only changes our own image canvas')
    combat=false; view.back.scripts.OnClick(); assert(not view:IsShown())
    Maps:OpenPlace(34); map:OnMapChanged(); assert(not view:IsShown())
    assert(not Maps:OpenPlace('missing'),'unknown place IDs are rejected')
    map.GetMapID=function() return 1429 end
    Maps:UpdatePlaceAnchor(); assert(not Maps.placeAnchor:IsShown())
    assert(Maps:OpenPlace('tram'),'place maps can be opened remotely from another zone')
    map:Hide(); assert(not view:IsShown())
    map:Show()
    do
        local getRect=C_Map.GetMapRectOnMap
        C_Map.GetMapRectOnMap=function() return 0,0,0,0 end
        for parent,ids in pairs({[1415]={34,36,90,309,409,533,33,70,109,289,329},
                [1414]={43,389,249,509,48,47,129,209,349}}) do
            map.GetMapID=function() return parent end
            Maps:UpdatePlaceAnchor()
            for _,id in ipairs(ids) do
                local pin=Maps.dungeonPins[id]
                assert(pin:IsShown(),"missing continent pin "..id)
                assert(math.abs(pin:GetWidth()*scroll:GetCanvasScale()-24)<.00001)
            end
        end
        map.GetMapID=function() return 1415 end
        Maps:UpdatePlaceAnchor()
        local dm=Maps.dungeonPins[36]
        local point=dm.points[1]
        assert(math.abs(point[4]/layer.layerWidth-.411)<.002 and math.abs(-point[5]/layer.layerHeight-.790)<.002)
        local oldControl,oldTom,oldPoint,oldSuper=IsControlKeyDown,TomTom,UiMapPoint,C_SuperTrack
        local oldSet,oldCan=C_Map.SetUserWaypoint,C_Map.CanSetUserWaypointOnMap
        local target,tracked
        IsControlKeyDown=function() return true end
        TomTom={AddWaypoint=function(_,zone,x,y) return {zone,x,y} end,
            SetCrazyArrow=function(_,uid) target=uid end}
        dm.scripts.OnClick(dm,"RightButton")
        assert(target[1]==1436 and target[2]==.426 and target[3]==.718 and not view:IsShown())
        Maps.tramEntrances[1].scripts.OnClick(nil,"RightButton")
        assert(target[1]==1453 and not view:IsShown())
        local oldShift,oldAlt=IsShiftKeyDown,IsAltKeyDown
        IsShiftKeyDown=function() return false end
        IsAltKeyDown=IsShiftKeyDown
        local surface=Maps.waypointSurface
        local oldCursor=map.GetNormalizedCursorPosition
        map.GetNormalizedCursorPosition=function() return .357,.522 end
        surface.IsMouseOver=function() return true end
        surface.scripts.OnEvent(surface,"MODIFIER_STATE_CHANGED")
        assert(surface:IsShown() and surface.passed[1]=="LeftButton" and #surface.passed==4)
        target=nil
        surface.scripts.OnMouseUp(surface,"RightButton")
        assert(target[1]==map:GetMapID() and target[2]==.357 and target[3]==.522)
        map.GetNormalizedCursorPosition=oldCursor
        assert(quick[6].text==Maps:T("TOMTOM_CANVAS"))
        quick[6].func()
        assert(not surface:IsShown() and not map:waypointClick("RightButton",.3,.5))
        dm.scripts.OnClick(dm,"RightButton")
        assert(target[1]==1436,"icon shortcuts stay independent")
        local box=Maps.optionsUI.checks.tomtomCanvas
        box:SetChecked(true); box.scripts.OnClick(box)
        assert(surface:IsShown())
        assert(not map:waypointClick("LeftButton",.3,.5))
        assert(map:waypointClick("RightButton",.357,.522))
        assert(target[1]==map:GetMapID() and target[2]==.357 and target[3]==.522)
        IsShiftKeyDown=function() return true end
        assert(not map:waypointClick("RightButton",.3,.5))
        IsShiftKeyDown=IsAltKeyDown
        UiMapPoint={CreateFromCoordinates=function(...) return {...} end}
        C_Map.CanSetUserWaypointOnMap=function(zone) return zone==1436 end
        C_Map.SetUserWaypoint=function(point) target=point end
        C_SuperTrack={SetSuperTrackedUserWaypoint=function(v) tracked=v end}
        TomTom.SetCrazyArrow=function() error("arrow unavailable") end
        target=nil
        dm.scripts.OnClick(dm,"RightButton")
        assert(not target and not tracked)
        TomTom=nil
        Maps:UpdateWaypointClick(); assert(not surface:IsShown())
        assert(not map:waypointClick("RightButton",.3,.5))
        IsShiftKeyDown,IsAltKeyDown=oldShift,oldAlt
        dm.scripts.OnClick(dm,"RightButton")
        assert(target[1]==1436 and target[2]==.426 and tracked)
        target=nil
        Maps.dungeonPins[409].scripts.OnClick(nil,"RightButton")
        assert(not target)
        C_Map.SetUserWaypoint=nil
        dm.scripts.OnClick(dm,"RightButton")
        assert(not target and not view:IsShown())
        IsControlKeyDown,TomTom,UiMapPoint,C_SuperTrack=oldControl,oldTom,oldPoint,oldSuper
        C_Map.SetUserWaypoint,C_Map.CanSetUserWaypointOnMap=oldSet,oldCan
        for _,pair in ipairs({{409,469,"BlackwingLair"},{509,531,"TheTempleofAhnQiraj"}}) do
            local pin=Maps.dungeonPins[pair[1]]
            local key="CL_"..pair[3]
            AtlasMaps[key]={Module="Atlas_ClassicWoW"}
            assert(pin.entranceKind=="raid")
            pin.scripts.OnClick(pin,"LeftButton")
            local items=OpenDropdown(Maps.raidDropdown)
            assert(#items==2 and not items[2].disabled)
            items[2].func()
            assert(view:IsShown() and view.placeID==pair[2])
            Maps:ClosePlace()
            AtlasMaps[key]=nil
        end
        C_Map.GetMapRectOnMap=getRect
    end
    local getRect=C_Map.GetMapRectOnMap
    C_Map.GetMapRectOnMap=function(city,parent)
        if city==1455 and (parent==1426 or parent==1415) then return .1,.3,.2,.6 end
        if city==1415 and parent==947 then return .4,.8,.1,.7 end
    end
    for _,parent in ipairs({1426,1415}) do
        map.GetMapID=function() return parent end
        Maps:UpdatePlaceAnchor()
        assert(Maps.placeAnchor:IsShown()==(not era),'Era has no Hall of Thanes overview marker')
        if not era then
            local position=Maps.placeAnchor.points[1]
            assert(math.abs(position[4]-layer.layerWidth*.188)<.00001 and math.abs(position[5]+layer.layerHeight*.4076)<.00001)
        end
    end
    local canvasScale=scroll:GetCanvasScale()
    if type(canvasScale)~='number' or canvasScale<=0 then canvasScale=1 end
    if not era then assert(math.abs(Maps.placeAnchor:GetWidth()*canvasScale-24)<.00001,'continent overview has a smaller marker') end
    map.GetMapID=function() return 947 end
    Maps:UpdatePlaceAnchor(); assert(Maps.placeAnchor:IsShown()==not era,'world dungeon overview is Forever-only')
    if not era then
        local worldPosition=Maps.placeAnchor.points[1]
        assert(math.abs(worldPosition[4]-layer.layerWidth*.4752)<.00001 and math.abs(worldPosition[5]+layer.layerHeight*.34456)<.00001)
        assert(math.abs(Maps.placeAnchor:GetWidth()*canvasScale-16)<.00001,'world overview also keeps a small marker')
        assert(Maps.placeAnchor.entranceKind=='dungeon' and not rawget(Maps.placeAnchor,'entranceBadge'),
            'overview uses a direct dungeon icon without a door or approach badge')
        Maps.placeAnchor.scripts.OnClick()
        assert(view:IsShown() and view.placeID==3065)
        Maps:ClosePlace()

    end
    assert(not Maps:OpenPlace('oldIronforge'),'the special approach map is restricted to Ironforge and Dun Morogh')
    local overviewEntries=OpenDropdown(Maps.placesDropdown)
    assert(#overviewEntries==11 and overviewEntries[9].value=='tram','the approach is not offered from overview menus')
    C_Map.GetMapRectOnMap=function() return nil end
    Maps:UpdatePlaceAnchor(); assert(not Maps.placeAnchor:IsShown(),'unknown parent projection must not guess a position')
    map.GetMapID=function() return 1426 end
    C_Map.GetMapRectOnMap=function() return 0,0,0,0 end
    Maps:UpdatePlaceAnchor(); assert(Maps.placeAnchor:IsShown()==not era,'Dun Morogh falls back to verified world bounds for a sibling city')
    local x,y=Maps:GetPlaceAnchorPosition(1426)
    assert(x>.55 and x<.65 and y>.25 and y<.35,'the fallback places the entrance in Ironforge in northeastern Dun Morogh')
    assert(era or math.abs(Maps.placeAnchor:GetWidth()*canvasScale-36)<.00001,'zone maps retain the more readable marker size')
    C_Map.GetMapRectOnMap=getRect
    local marker=Widget()
    for _,kind in ipairs({'passage','dungeon','raid','dungeonApproach','raidApproach'}) do
        Maps:ApplyEntranceIcon(marker,kind); Maps:SizeEntranceIcon(marker,2)
        local expected=(kind=='dungeon' or kind=='raid') and 16 or 10
        assert(marker:GetWidth()==expected,'portals are larger than doors and keep their display size under zoom')
        local badge=rawget(marker,'entranceBadge')
        if kind=='dungeonApproach' or kind=='raidApproach' then
            assert(badge:IsShown() and badge:GetWidth()==10)
        else assert(not badge or not badge:IsShown()) end
    end
    local follow,playerMap=Maps.db.followPlayerZone,Maps.playerMapID
    Maps:ClosePlace(); Maps.db.followPlayerZone=true
    map.GetMapID=function() return 1455 end; Maps.playerMapID=1455; Maps.playerPlaceID=nil
    UnitPosition=function() return 34.1,-10.1,0,369 end
    Maps:FollowPlayerPlace(false)
    assert(view:IsShown() and view.placeID=='tram' and Maps.autoPlaceID=='tram')
    view.back.scripts.OnClick(); Maps:FollowPlayerPlace(false)
    assert(not view:IsShown(),'back is not undone by repeated subzone events')
    Maps:FollowPlayerPlace(true); assert(view:IsShown(),'opening the map inside the tram selects its view')
    UnitPosition=function() return 0,0,0,0 end
    Maps:FollowPlayerPlace(false); assert(not view:IsShown(),'leaving the tram closes an automatically selected view')
    Maps.playerPlaceID=nil; Maps.playerMapID=1429
    UnitPosition=function() return 0,0,0,369 end
    Maps:FollowPlayerPlace(false); assert(not view:IsShown(),'deliberately browsing another map is preserved')
    Maps.db.followPlayerZone=false; Maps:FollowPlayerPlace(true)
    assert(not view:IsShown(),'automatic place selection respects the follow-zone option')
    Maps.db.followPlayerZone=true; map:Hide(); Maps:FollowPlayerPlace(true)
    assert(not view:IsShown() and not map:IsShown(),'entering the tram never opens a closed map window')
    map:Show(); assert(view:IsShown() and view.placeID=='tram','the actual map OnShow selects the tram')
    Maps:ClosePlace()
    -- City portals use independent measured positions; neither appears on overviews.
    UnitPosition=function() return 0,0,0,0 end
    local selected=1453
    map.GetMapID=function() return selected end
    local changes=0
    map.SetMapID=function(_,id) selected=id; changes=changes+1; map:OnMapChanged() end
    Maps:ClosePlace(); Maps:UpdatePlaceAnchor()
    assert(Maps.tramEntrances[1]:IsShown() and not Maps.tramEntrances[2]:IsShown())
    local product=era and 'era' or 'forever'
    local sb=Maps.terrainCatalog[product].maps[1453].bounds
    local sp=Maps.tramEntrances[1].points[1]
    assert(math.abs(sp[4]-(sb.west-521.5)/(sb.west-sb.east)*layer.layerWidth)<.00001)
    assert(Maps.tramEntrances[1].icon.texture:find('Stations'))
    do
        local timer,clocks,state=Maps.db.tramTimerTest,Maps.Transit.clocks,Maps.tramTimerState
        Maps.db.tramTimerTest,Maps.Transit.clocks,Maps.tramTimerState=true,{},{}
        local waiting=GetLocale()=="deDE" and "Warte auf Daten" or "Waiting for data"
        assert(Maps:GetTramTimerText(1453)==waiting)
        local routes,info=Maps.Transit.routes,C_Map.GetMapInfo
        C_Map.GetMapInfo=function() return {name="Test"} end
        Maps.Transit.routes=Maps.transportCatalog[product]
        assert(Maps.Transit:StopText(241,1,0):find(waiting,1,true))
        assert(Maps.Transit:StopText(285,1,0):find(waiting,1,true))
        Maps.Transit.routes,C_Map.GetMapInfo=routes,info
        Maps.db.tramTimerTest,Maps.Transit.clocks,Maps.tramTimerState=timer,clocks,state
    end
    local uv=Maps.tramEntrances[1].icon.texCoord
    assert(uv[1]==.5 and uv[2]==1 and uv[3]==0 and uv[4]==1)
    Maps.tramEntrances[1].scripts.OnClick(); assert(view:IsShown() and view.placeID=='tram')
    assert(view.tramExits[1]:IsShown() and view.tramExits[2]:IsShown())
    assert(not Maps.tramEntrances[1]:IsShown(),'city entrance is hidden behind custom view')
    local tp=view.tramExits[1].points[1]
    local b=view.data.bounds
    assert(math.abs(tp[4]-(b.west-70.099998474121)/(b.west-b.east)*1002)<.00001)
    assert(math.abs(tp[5]+(b.north+2491)/(b.north-b.south)*668)<.00001)
    view.tramExits[2].scripts.OnClick()
    assert(selected==1455 and changes==1 and not view:IsShown(),'Ironforge exit opens the native city map')
    Maps:UpdatePlaceAnchor(); assert(Maps.tramEntrances[2]:IsShown() and not Maps.tramEntrances[1]:IsShown())
    Maps.tramEntrances[2].scripts.OnClick()
    combat=true; view.tramExits[1].scripts.OnClick()
    assert(changes==1 and Maps.tramDestination==1453 and view:IsShown(),'combat defers native navigation')
    combat=false; Maps:FlushTramDestination()
    assert(selected==1453 and changes==2 and not view:IsShown())
    Maps:OpenPlace('tram'); combat=true; view.tramExits[2].scripts.OnClick()
    Maps:ClosePlace(); combat=false; Maps:FlushTramDestination()
    assert(changes==2,'closing the view cancels a deferred exit click')
    selected=1429; Maps:UpdatePlaceAnchor()
    assert(Maps.tramEntrances[1]:IsShown() and not Maps.tramEntrances[2]:IsShown())
    selected=1426; Maps:UpdatePlaceAnchor()
    assert(not Maps.tramEntrances[1]:IsShown() and Maps.tramEntrances[2]:IsShown())
    local nativeRect=C_Map.GetMapRectOnMap
    C_Map.GetMapRectOnMap=function(city,parent)
        if (city==1453 or city==1455) and parent==1415 then
            return city==1453 and .2 or .4,city==1453 and .3 or .5,.3,.4
        end
        if city==1415 and parent==947 then return .6,.9,.1,.9 end
    end
    for _,id in ipairs({1415,947}) do
        selected=id; Maps:UpdatePlaceAnchor()
        assert(Maps.tramEntrances[1]:IsShown() and Maps.tramEntrances[2]:IsShown())
        local x,y=Maps:GetTramEntrancePosition(1,id)
        local cityX,cityY=Maps:GetTramEntrancePosition(1,1453)
        local cx,cy=.2+.1*cityX,.3+.1*cityY
        if id==947 then cx,cy=.6+.3*cx,.1+.8*cy end
        assert(math.abs(x-cx)<.00001 and math.abs(y-cy)<.00001,'parent projection preserves the measured entrance')
        assert(math.abs(Maps.tramEntrances[1]:GetWidth()*scroll:GetCanvasScale()-22)<.00001)
    end
    C_Map.GetMapRectOnMap=nativeRect
    selected=1431; Maps:UpdatePlaceAnchor()
    assert(not Maps.tramEntrances[1]:IsShown() and not Maps.tramEntrances[2]:IsShown())
    Maps.db.followPlayerZone,Maps.playerMapID=follow,playerMap
    Maps.playerPlaceID=nil
    map.GetMapID,map.SetMapID,UnitPosition=getMapID,setMapID,unitPosition
    IsMouseButtonDown,GetPlayerFacing,GameTooltip=mouseDown,facing,tooltip
    map:Show()
    AtlasMaps,AtlasMaps_NPC_DB=nil,nil
    print('PASS: remote place maps, verified entrance anchor, independent pan/zoom/combat input and native map isolation.')
end

do
    assert(Maps.db.mapTrace==true)
    Maps.db.mapTrace=false
    Maps:ClearMapTrace()
    assert(Maps:MapReport()=="")
    Maps.db.mapTrace=true
    local old=debugprofilestop
    debugprofilestop=function() return 7 end
    Maps:RecordMapMetric("Terrain",3)
    Maps:RecordMapMetric("Terrain",5)
    Maps:RecordMapMetric("ADDON_ACTION_BLOCKED")
    Maps.db.mapStats.extra="PrivateName"
    local report=Maps:MapReport()
    assert(report:find("Terrain n=2 avg=3.000 ms max=4.000 ms",1,true))
    assert(report:find("ADDON_ACTION_BLOCKED n=1",1,true) and not report:find("PrivateName"))
    debugprofilestop=old
    local box=Maps.optionsUI.checks.mapTrace
    box:SetChecked(false); box.scripts.OnClick(box)
    assert(not Maps.db.mapStats and Maps:MapReport()=="")
end

do
    local callbacks,chat={},{}
    local previousPrint=PatchTools.Print
    function PatchTools:Print(message)
        assert(not message:find("PatchToolsMaps|r",1,true))
        table.insert(chat,"PatchTools: "..message)
    end
    EventRegistry={RegisterCallback=function(_,event,fn) callbacks[event]=fn end}
    DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) table.insert(chat,msg) end}
    local stamp=1700000000
    GetServerTime=function() return stamp end
    BugGrabber={GetErrorByID=function() return {message="PrivateName",stack="PatchToolsMaps\\Places.lua:164: PrivateName"} end}
    Maps:InstallMapTrace()
    Event("ADDON_ACTION_BLOCKED","Other")
    Maps:TraceLuaError({source="Other",message="PatchToolsMaps/Places.lua:41"})
    assert(not Maps.faultPending and #chat==0)
    combat=true
    callbacks["BugGrabber.BugGrabbed"](nil,"id")
    assert(not Maps.db.mapStats)
    Maps.db.mapTrace=true
    callbacks["BugGrabber.BugGrabbed"](nil,"id")
    combat=true; Maps:RemindMapTrace(); assert(#chat==0)
    combat=false; Event("PLAYER_REGEN_ENABLED"); Maps:RemindMapTrace()
    assert(#chat==1 and chat[1]:find("|Haddon:PatchToolsMaps:report",1,true))
    Maps:RecordArrival(241,1,100,374)
    Maps:RecordArrival(241,2,275,374)
    Maps:RecordArrival(241,1,450,374)
    Maps:RecordArrival(241,1,802,374)
    Maps:RecordArrival(241,1,1502,374)
    callbacks.SetItemRef(nil,"addon:PatchToolsMaps:report")
    local f=Maps.traceWindow
    assert(f:IsShown() and f.url:GetText()=="https://reports.taskwolf.de/")
    assert(f.help:GetText()==Maps:T("TRACE_PRIVATE"))
    assert(f.disable:IsShown() and f.privacy:GetText()==Maps:T("TRACE_PRIVACY"))
    assert(not rawget(f,"share"))
    assert(chat[1]:find("PatchTools: "..Maps:T("TRACE_FAULT"),1,true)==1)
    local text=f.report:GetText()
    assert(text:find("Lua Places:164 x1",1,true) and not text:find("PrivateName"))
    assert(text:find("n=2 sum=702.00 avg=351.00 min=350.00 max=352.00",1,true))
    Maps:RecordArrival(241,1,1855,374)
    f.done.scripts.OnClick()
    assert(not f:IsShown() and Maps:MapReport():find("n=1 sum=353.00",1,true))
    local oldResting=IsResting
    IsResting=function() return false end
    stamp=stamp+3600; Maps:RemindMapTrace(); assert(#chat==1)
    IsResting=function() return true end
    Event("PLAYER_UPDATE_RESTING"); assert(#chat==2)
    assert(chat[2]:find("PatchTools: "..Maps:T("TRACE_READY"),1,true)==1)
    assert(chat[2]:find("|Haddon:PatchToolsMaps:report",1,true))
    stamp=stamp+3599; Maps:RemindMapTrace(); assert(#chat==2)
    stamp=stamp+1; Maps:RemindMapTrace(); assert(#chat==3)
    IsResting=oldResting
    Maps:OpenMapTrace()
    f.disable.scripts.OnClick()
    assert(not Maps.db.mapTrace and not f:IsShown() and f.report:GetText()=="")
    assert(not Maps.tripStarts and not Maps.db.mapStats)
    local box=Maps.optionsUI.checks.mapTrace
    box:SetChecked(false); box.scripts.OnClick(box)
    local msg="GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'PatchToolsMaps'"
    local errors={{session=7,message=msg,stack="ShouldShowMawBuffs PrivateName"},
        {session=7,message="LUA_WARNING: "..msg,stack="InvokeOnAnyEditModeSystemAnchorChanged"},
        {session=7,message="PatchToolsMaps/AtlasPanel.lua:42: PrivateName"},
        {session=6,message=msg},{session=7,message=msg:gsub("PatchToolsMaps","Other")}}
    BugGrabber.GetDB=function() return errors end
    BugGrabber.GetSessionId=function() return 7 end
    SlashCmdList.PATCHTOOLSMAPS("report")
    local report=f.report:GetText()
    assert(f.url:GetText()=="https://reports.taskwolf.de/" and report:find("PTM1|",1,true))
    local build=PT.BuildPortalReport
    PT.BuildPortalReport=function() return "PT3|synthetic" end
    callbacks.SetItemRef(nil,"addon:PatchToolsMaps:report")
    assert(f.report:GetText()=="PT3|synthetic" and not f.done:IsShown() and not f.disable:IsShown())
    PT.BuildPortalReport=build
    assert(report:find("AuraMawBuffs") and report:find("AuraEditMode") and not report:find("AuraSecret"))
    assert(report:find("AtlasPanel:42") and not report:find("PrivateName") and not Maps.db.mapStats and not Maps.db.mapTrace)
    local n=#chat
    Event("ADDON_ACTION_BLOCKED","PatchToolsMaps")
    Event("ADDON_ACTION_BLOCKED","PatchToolsMaps")
    Maps:RemindMapTrace()
    assert(#chat==n+1 and not Maps.db.mapStats)
    Maps:TraceLuaError(errors[1])
    Maps:RemindMapTrace()
    assert(#chat==n+1)
    stamp=stamp+301; Maps:RemindMapTrace()
    assert(#chat==n+2)
    callbacks.SetItemRef(nil,"addon:PatchToolsMaps:report")
    assert(f.report:GetText():find("Detected: ADDON_ACTION_BLOCKED",1,true))
    assert(f.report:GetText():find("Detected: AuraMawBuffs",1,true))
    local code=f.report:GetText():match("PTM1[^\n]+")
    assert(code:find("PTM1|"..(era and "E" or "F").."|0.4.0-terrain.49|",1,true)==1)
    assert(code:find("|AuraMawBuffs",1,true))
    assert(not f.report:GetText():find("PrivateName") and not Maps.db.mapStats)
    Maps.db.mapTrace=true
    Maps:TraceLuaError(errors[1]); Maps:TraceLuaError(errors[2]); Maps:TraceLuaError(errors[5])
    assert(Maps.db.mapStats.faults==2 and Maps:MapReport():find("AuraOutsideCombat n=2"))
    local previousTime,previousSecurity,refresh=GetTime,issecurevariable,Maps.Refresh
    local refreshes=0
    Maps.Refresh=function(...) refreshes=refreshes+1; return refresh(...) end
    map:Show(); map:Hide(); refreshes=0
    for i=1,24 do Maps:TraceMapStep("Wheel") end
    GetTime=function() return 105 end
    issecurevariable=function(_,key) if key=="currentScale" then return false,"PatchToolsMaps" end return true end
    combat=true; Event("PLAYER_REGEN_DISABLED")
    Maps:TraceLuaError({message=msg,stack="Blizzard_ObjectiveTracker PrivateName"})
    local snapshot=Maps:MapReport(true)
    assert(snapshot:find("HiddenDs 50") and snapshot:find("Step AuraTracker 0 1 0 ...M.."))
    assert(select(2,snapshot:gsub("Step ",""))==20 and not snapshot:find("PrivateName"))
    combat=false; Event("PLAYER_REGEN_ENABLED")
    assert(refreshes==0 and not Maps:MapReport():find("Step CombatEnd"))
    map:Show(); Event("PLAYER_REGEN_ENABLED")
    assert(refreshes>0)
    Maps:ClearMapTrace()
    assert(not Maps.traceHistory and not Maps:MapReport():find("Step "))
    Maps.Refresh,GetTime,issecurevariable=refresh,previousTime,previousSecurity
    PatchTools.Print=previousPrint
    print("PASS clickable trace, deferred combat, redaction, trip statistics and snapshot acknowledgement")
end
