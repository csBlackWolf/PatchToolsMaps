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

function Maps:SizeEntranceIcon(button,scale,overview)
    if type(scale)~="number" or scale<=0 then scale=1 end
    local portal=button.entranceKind=="dungeon" or button.entranceKind=="raid"
    local size=overview and (button.entranceKind=="tramStop" and 22 or 16) or portal and 32 or button.entranceKind=="tramStop" and 32 or 20
    button:SetSize(size/scale,size/scale)
    if rawget(button,"entranceBadge") then
        local badgeSize=overview and 14 or 20
        button.entranceBadge:SetSize(badgeSize/scale,badgeSize/scale)
        button.entranceBadge:ClearAllPoints()
        button.entranceBadge:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",(overview and 5 or 8)/scale,-3/scale)
    end
end
