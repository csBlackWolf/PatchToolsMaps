local _,Maps=...
local function Text(parent,font)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    f:SetJustifyH("LEFT"); f:SetWordWrap(false)
    return f
end
local function Button(parent,title,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,23); b:SetText(title); b:SetScript("OnClick",fn)
    return b
end
local function Panel(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetFrameLevel(parent:GetFrameLevel()+40)
    f:EnableMouse(true); f:EnableMouseWheel(true)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(.045,.033,.023,.99)
    return f
end
local function Join(value)
    if type(value)=="table" then return table.concat(value,", ") end
    return tostring(value or "")
end
local function Name(key,fallback)
    local zone=AtlasMaps[key].ZoneName
    local name=Join(type(zone)=="table" and zone[1] or zone)
    return name~="" and name or (fallback and Maps:T(fallback)) or key:sub(4)
end
local function Info(data)
    local level,size=Join(data.LevelRange),Join(data.PlayerLimit)
    return (level~="" and Maps:T("ATLAS_LEVEL").." "..level or "")..
        (size~="" and "   "..size.." "..Maps:T("ATLAS_SIZE") or "")
end
function Maps:AtlasTitle(key,fallback)
    return Name(key,fallback).."  |cffffffff"..Info(AtlasMaps[key]).."|r"
end

-- Map labels and loot tables can use different languages and orderings.
local module="AtlasLootClassic_DungeonsAndRaids"
local aliases={
    HallofThanes="TheHallOfThanes", RagefireChasm="Ragefire",
    KroldokStronghold="TheKrolDokStronghold", RuinsofLordaeron="TheRuinsOfLordaeron",
    DrownedCity="TheDrownedCity",AlcazPrison="TheAlcazPrison",
    CityofDalaranA="TheCityOfDalaran",CityofDalaranB="TheCityOfDalaran",
    BlackrockSpireLower="LowerBlackrockSpire",BlackrockSpireUpper="UpperBlackrockSpire",
    SMGraveyard="ScarletMonasteryGraveyard",SMLibrary="ScarletMonasteryLibrary",
    SMArmory="ScarletMonasteryArmory",SMCathedral="ScarletMonasteryCathedral",
    ZulGurub="Zul'Gurub",ZulFarrak="Zul'Farrak",TheSunkenTemple="TheTempleOfAtal'Hakkar",
    BlackfathomDeepsA="BlackfathomDeeps",BlackfathomDeepsB="BlackfathomDeeps",
    BlackfathomDeepsC="BlackfathomDeeps",MaraudonA="Maraudon",MaraudonB="Maraudon",
}
local thanes={[3493]="Faldrim Anvilmar",[3494]="Plunder",[3495]="Magmatus",[3496]="Durgen Dirgehammer"}
local function Marker(label)
    local plain=label:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    return plain:match("^%s*([%w']+)%)")
end
local function Clean(label)
    return (label:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t",""):gsub("^%s*[%w']+%)%s*",""):gsub("%s*%b()",""):gsub("^%s+",""):gsub("%s+$",""):lower())
end
local function ShowLoot(key,entry)
    local al=AtlasLoot
    local db=al.ItemDB:Get(module)
    local short=key:sub(4)
    local id=aliases[short] or short
    if short=="OnyxiasLair" then id=db.OnyxiasLairNew and "OnyxiasLairNew" or "Onyxia" end
    local section=db[id]
    if not section or not section.items then return end
    local target=Clean(entry[1])
    local english=short=="HallofThanes" and thanes[entry[2]]
    local found
    for i,boss in ipairs(section.items) do
        if not boss.ExtraList and type(boss.name)=="string" and
            ((target~="" and Clean(boss.name)==target) or (english and Clean(boss.name)==Clean(english))
             or (type(entry[2])=="number" and entry[2]>100000 and boss.npcID==entry[2])) then
            if found then return end
            found=i
        end
    end
    if not found or InCombatLockdown() then return end
    local frame=al.GUI.frame
    if not (frame and frame.moduleSelect and frame.subCatSelect and frame.boss) then return end
    frame:Show()
    frame.moduleSelect:SetSelected(module)
    frame.subCatSelect:SetSelected(id)
    frame.boss:SetSelected(found)
    if frame.boss.GetSelected then
        local selected=frame.boss:GetSelected()
        if not selected or selected.id~=found then return end
    end
    frame:Raise()
    return true
end
local function Loot(key,entry)
    local al=AtlasLoot
    if not al or not al.Loader or not al.ItemDB or not al.GUI then return end
    if InCombatLockdown() then PatchTools:Print(Maps:T("ATLAS_COMBAT")); return end
    local function loaded()
        local ok,shown=pcall(ShowLoot,key,entry)
        if not ok or not shown then PatchTools:Print(Maps:T("ATLAS_MISSING")) end
    end
    local ok,state=pcall(al.Loader.LoadModule,al.Loader,module,loaded)
    if not ok or type(state)=="string" then PatchTools:Print(Maps:T("ATLAS_MISSING")) end
end

local function Highlight(view,entry)
    for _,buttons in ipairs({view.atlasPins,view.legend.rows}) do
        for _,button in ipairs(buttons) do
            button.glow:SetShown(entry~=nil and button.entry==entry)
        end
    end
end
local function LinkButton(view,parent)
    local b=CreateFrame("Button",nil,parent)
    b.glow=b:CreateTexture(nil,"BACKGROUND")
    b.glow:SetAllPoints(); b.glow:SetColorTexture(1,.72,.08,.42); b.glow:Hide()
    b:SetScript("OnEnter",function()
        Highlight(view,b.entry)
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetText(b.label,1,1,1,1,true)
        if AtlasLoot and b.loot then GameTooltip:AddLine(Maps:T("ATLAS_LOOT"),1,.82,0,true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() Highlight(view,nil); GameTooltip:Hide() end)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(_,button)
        if button=="RightButton" then Maps:ClosePlace()
        elseif b.loot then Loot(view.data.atlasKey,b.entry) end
    end)
    return b
end
local function Bind(button,entry)
    button.entry,button.label=entry,entry[1]
    button.loot=tonumber(Marker(entry[1]) or "") or (type(entry[2])=="number" and entry[2]<10000)
    button:Show()
end
local function Layout(view)
    local show=view.data.atlasKey and Maps.db.atlasLegend~=false
    view.legend:SetShown(not not show)
    local width=math.min(245,math.floor(view:GetWidth()*.37))
    view.legend:SetWidth(width)
    view.viewport:ClearAllPoints()
    view.viewport:SetPoint("TOPLEFT",0,-30)
    view.viewport:SetPoint("BOTTOMRIGHT",show and -width or 0,0)
    view.layoutKey=nil
end
function Maps:InstallAtlasPanel(view,controls)
    local panel=Panel(view)
    view.legend=panel
    panel:SetPoint("TOPRIGHT",0,-30); panel:SetPoint("BOTTOMRIGHT")
    panel.rows={}
    panel.location=Text(panel,"GameFontNormalSmall")
    panel.location:SetPoint("TOPLEFT",8,-8); panel.location:SetPoint("TOPRIGHT",-8,-8)
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",4,-32); scroll:SetPoint("BOTTOMRIGHT",-26,5)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(200,1); scroll:SetScrollChild(content)
    panel.scroll,panel.content=scroll,content
    scroll:HookScript("OnSizeChanged",function(_,width) content:SetWidth(math.max(1,width)) end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(_,delta)
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()-delta*48)))
    end)
    view.legendButton=Button(controls,self:T("ATLAS_LEGEND"),92,function()
        self.db.atlasLegend=self.db.atlasLegend==false
        Layout(view); self:LayoutPlaceView()
    end)
    view.legendButton:SetPoint("TOPRIGHT",-100,-3)
    view.title:SetPoint("TOPRIGHT",-198,-9)
    view.title:SetJustifyH("LEFT"); view.title:SetWordWrap(false)
    view:HookScript("OnSizeChanged",function() if view:IsShown() and view.data then Layout(view) end end)
end

-- Atlas gives the upper-left corner of a 12x12 marker on a 512x512 image.
-- Keep two image pixels of hit padding on each side as the canvas zooms.
local atlasScale=668/512
local markerHalf=6
local hitSize=(markerHalf*2+4)*atlasScale
-- Optical centers of the printed glyphs in Atlas_ClassicWoW 1.55.00.
-- The wider green 1' already lines up with the standard button center.
local thaneCenters={
    [3493]={4,7.5}, [3494]={4,7.5}, [3495]={4,7.5}, [3496]={4,7.5},
    [10001]={5,7.5}, [281030]={5.5,7},
}
function Maps:FillAtlasPanel(view,key)
    view.legendButton:SetShown(key~=nil)
    Layout(view)
    local panel=view.legend
    local data=key and AtlasMaps[key]
    local entries,markers,count={},{},0
    panel.location:SetText(data and Join(data.Location) or "")
    for _,entry in ipairs(data or {}) do
        if type(entry)=="table" and type(entry[1])=="string" and entry[1]~="" then
            count=count+1
            if entry[2] then entries[entry[2]]=entry end
            local mark=Marker(entry[1])
            if mark then
                if markers[mark]==nil then markers[mark]=entry else markers[mark]=false end
            end
            local row=panel.rows[count]
            if not row then
                row=LinkButton(view,panel.content)
                panel.rows[count]=row
                row:SetPoint("TOPLEFT",0,-(count-1)*23); row:SetPoint("TOPRIGHT",0,-(count-1)*23); row:SetHeight(23)
                row.text=Text(row)
                row.text:SetPoint("LEFT",4,0); row.text:SetPoint("RIGHT",-4,0)
            end
            Bind(row,entry); row.text:SetText(row.label)
        end
    end
    for i=count+1,#panel.rows do panel.rows[i]:Hide() end
    panel.content:SetHeight(math.max(1,count*23)); panel.scroll:SetVerticalScroll(0)
    local rows=key and type(AtlasMaps_NPC_DB)=="table" and AtlasMaps_NPC_DB[key]
    count=0
    for _,row in ipairs(type(rows)=="table" and rows or {}) do
        local x,y=row[3],row[4]
        local entry=entries[row[2]] or markers[tostring(row[1])]
        if entry and type(x)=="number" and type(y)=="number" and x>=0 and x<=512 and y>=0 and y<=512 then
            count=count+1
            local pin=view.atlasPins[count]
            if not pin then
                pin=LinkButton(view,view.canvas)
                view.atlasPins[count]=pin
                pin:SetSize(hitSize,hitSize)
                pin.mark=pin:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
                pin.mark:SetPoint("CENTER")
            end
            pin:ClearAllPoints()
            local center=key=="CF_HallofThanes" and not data.DynamicMarkers and thaneCenters[row[2]]
            local cx=x+(center and center[1] or markerHalf)
            local cy=y+(center and center[2] or markerHalf)
            pin:SetPoint("CENTER",view.canvas,"TOPLEFT",167+cx*atlasScale,-cy*atlasScale)
            Bind(pin,entry)
            pin.mark:SetText(data.DynamicMarkers and tostring(row[1]) or "")
        end
    end
    for i=count+1,#view.atlasPins do view.atlasPins[i]:Hide() end
    Highlight(view,nil)
end

local function Available(key)
    return type(key)=="string" and Maps.AtlasKey(key)==key
end
function Maps:HasAtlasMaps()
    for key in pairs(AtlasMaps or {}) do if Available(key) then return true end end
end

local function Continents()
    local layouts=Atlas and Atlas.dropdowns and Atlas.dropdowns.DropDownLayouts
    local groups=layouts and layouts[ATLAS_DDL_CONTINENT]
    local result={}
    if groups then
        for _,k in ipairs(groups[ATLAS_DDL_CONTINENT_EASTERN] or {}) do result[k]=1 end
        for _,k in ipairs(groups[ATLAS_DDL_CONTINENT_KALIMDOR] or {}) do result[k]=2 end
    end
    return result
end
local levels={{1,19},{20,29},{30,39},{40,49},{50,59},{60,60}}
local sizes={5,10,20,25,40}
local function Matches(data,level,size)
    if level then
        local range=Join(data.LevelRange)
        local a,b=range:match("(%d+)%D+(%d+)")
        local low=tonumber(a or range:match("%d+"))
        if not low or low>level[2] or (tonumber(b) or low)<level[1] then return false end
    end
    if not size then return true end
    for v in Join(data.PlayerLimit):gmatch("%d+") do if tonumber(v)==size then return true end end
    return false
end

local function Refresh(browser)
    local land,level,size=browser.land,browser.level,browser.size
    local list={}
    local groups=Continents()
    for key,data in pairs(AtlasMaps or {}) do
        if Available(key) and (land==0 or land==groups[key]) and Matches(data,levels[level],sizes[size]) then
            list[#list+1]={key=key,name=Name(key),info=Info(data)}
        end
    end
    table.sort(list,function(a,b) return a.name<b.name or (a.name==b.name and a.key<b.key) end)
    browser.landButton:SetText(Maps:T(land==0 and "ATLAS_ALLLAND" or land==1 and "ATLAS_EAST" or "ATLAS_WEST"))
    browser.levelButton:SetText(level==0 and Maps:T("ATLAS_ALLLEVEL") or Maps:T("ATLAS_LEVEL").." "..(level==#levels and "60" or table.concat(levels[level],"-")))
    browser.sizeButton:SetText(size==0 and Maps:T("ATLAS_ALLSIZE") or sizes[size].." "..Maps:T("ATLAS_SIZE"))
    browser.pages=math.max(1,math.ceil(#list/10))
    browser.page=math.max(1,math.min(browser.pages,browser.page))
    browser.status:SetText(#list==0 and Maps:T("ATLAS_EMPTY") or browser.page.." / "..browser.pages)
    for i,b in ipairs(browser.rows) do
        local entry=list[(browser.page-1)*10+i]
        b:SetShown(entry~=nil)
        if entry then
            b.key=entry.key
            b.name:SetText(entry.name); b.info:SetText(entry.info)
        end
    end
end

function Maps:OpenAtlasBrowser()
    local f=self.atlasBrowser
    if not f then
        local parent=self.map.ScrollContainer
        f=Panel(parent); self.atlasBrowser=f
        f:SetFrameLevel(self.placeView:GetFrameLevel()+120)
        f:SetPoint("CENTER"); f:SetSize(550,388)
        f.land,f.level,f.size,f.page=0,0,0,1
        local function cycle(key,x,width,count)
            local b=Button(f,"",width,function()
                f[key]=(f[key]+1)%(count+1); f.page=1; Refresh(f)
            end)
            b:SetPoint("TOPLEFT",x,-42)
            f[key.."Button"]=b
        end
        cycle("land",12,195,2); cycle("level",212,145,#levels); cycle("size",362,176,#sizes)
        local title=Text(f,"GameFontNormalLarge")
        title:SetPoint("TOPLEFT",15,-14); title:SetText(self:T("PLACE_INSTANCES"))
        Button(f,self:T("ATLAS_CLOSE"),95,function() f:Hide() end):SetPoint("TOPRIGHT",-12,-9)
        Button(f,self:T("ATLAS_RESET"),122,function()
            f.land,f.level,f.size,f.page=0,0,0,1; Refresh(f)
        end):SetPoint("TOPRIGHT",-111,-9)
        f.rows={}
        for i=1,10 do
            local row=CreateFrame("Button",nil,f)
            f.rows[i]=row
            row:SetPoint("TOPLEFT",12,-73-(i-1)*27); row:SetSize(526,26)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            row.name=Text(row,"GameFontHighlight"); row.name:SetWidth(315); row.name:SetPoint("LEFT",5,0)
            row.info=Text(row,"GameFontNormalSmall"); row.info:SetPoint("RIGHT",-5,0)
            row:SetScript("OnClick",function() self:OpenPlace(row.key) end)
        end
        local function page(delta) f.page=f.page+delta; Refresh(f) end
        Button(f,"<",45,function() page(-1) end):SetPoint("BOTTOM",-110,10)
        Button(f,">",45,function() page(1) end):SetPoint("BOTTOM",110,10)
        f.status=Text(f,"GameFontNormal"); f.status:SetPoint("BOTTOM",0,16)
        f:SetScript("OnMouseWheel",function(_,d) page(d>0 and -1 or 1) end)
        f:SetScript("OnMouseDown",function(_,b) if b=="RightButton" then f:Hide() end end)
    end
    local parent=self.map.ScrollContainer
    f:SetScale(math.max(.3,math.min(1,parent:GetWidth()/550,parent:GetHeight()/388)))
    Refresh(f); f:Show()
end
