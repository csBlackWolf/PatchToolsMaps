local _, Maps = ...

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
    if kind=="tram" then
        -- Original neutral mine cart; the installed clients use different sheets.
        button.icon:SetTexture(136441)
        if era then button.icon:SetTexCoord(0,16/128,0,16/128)
        else button.icon:SetTexCoord(16/256,32/256,0,16/512) end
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
    local size=overview and (button.entranceKind=="tram" and 22 or 16) or portal and 32 or button.entranceKind=="tram" and 32 or 20
    button:SetSize(size/scale,size/scale)
    if rawget(button,"entranceBadge") then
        local badgeSize=overview and 14 or 20
        button.entranceBadge:SetSize(badgeSize/scale,badgeSize/scale)
        button.entranceBadge:ClearAllPoints()
        button.entranceBadge:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",(overview and 5 or 8)/scale,-3/scale)
    end
end
