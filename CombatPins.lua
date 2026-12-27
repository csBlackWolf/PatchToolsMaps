local _, Maps = ...

-- Only the world map we manage is guarded. Native marker input settings can
-- be refreshed after combat; tooltips and the markers themselves stay active.
function Maps:InstallCombatPinInput()
    if self.pinInputGuard or not (PatchTools and PatchTools.isForever) then return end
    if not MapCanvasPinMixin or type(MapCanvasPinMixin.CheckMouseButtonPassthrough)~="function" then return end
    -- The first pin of a newly created pool must be discovered before OnAcquired.
    -- Without this boundary keep the native zoom fallback.
    local scroll=self.map.ScrollContainer
    if not scroll or type(scroll.MarkCanvasDirty)~="function" then return end
    local guard=self.DeferredPinInput.New(self.map,function() return InCombatLockdown() end)
    self.pinInputGuard=guard
    local native={CheckMouseButtonPassthrough=MapCanvasPinMixin.CheckMouseButtonPassthrough}
    if SuperTrackablePinMixin and type(SuperTrackablePinMixin.UpdateMousePropagation)=="function" then
        native.UpdateMousePropagation=SuperTrackablePinMixin.UpdateMousePropagation
    end
    local function Prepare(object)
        if type(object)~="table" or type(object.GetMap)~="function"
            or (object.IsForbidden and object:IsForbidden()) then return end
        for name,method in pairs(native) do
            if rawget(object,name)==method then guard:Wrap(object,name) end
        end
    end
    local pools=setmetatable({},{__mode="k"})
    local function PreparePools(force)
        for template,pool in pairs(self.map.pinPools or {}) do
            -- The native share action calls protected CopyToClipboard. Leave
            -- both this pool and its pins entirely under Blizzard control.
            if template ~= "WaypointLocationPinTemplate" then
                local state=pools[pool]
                if not state then state={}; pools[pool]=state end
                local hooked=false
                local changed=false
                -- Observe the individual object before Acquire returns, rather
                -- than walking every active AND cached marker on every dirty pin.
                -- Older pools expose only their reset callback (also called for
                -- newly created objects); newer pools expose AddObject directly.
                local names=type(pool.AddObject)=="function" and {"AddObject"} or {"resetFunc","resetterFunc"}
                for _,name in ipairs(names) do
                    if type(pool[name])=="function" then
                        hooked=true
                        if state[name]~=pool[name] then
                            hooksecurefunc(pool,name,function(_,pin) Prepare(pin) end)
                            state[name]=pool[name]
                            changed=true
                        end
                    end
                end
                -- Scan existing pins once, and again after a callback replacement
                -- or addon load. Unknown pool implementations keep the old safe
                -- fallback until they offer a per-object callback we can observe.
                if force or changed or not state.scanned or not hooked then
                    for _,enumerator in ipairs({"EnumerateActive","EnumerateInactive"}) do
                        if type(pool[enumerator])=="function" then
                            for pin in pool[enumerator](pool) do Prepare(pin) end
                        end
                    end
                    state.scanned=true
                end
            end
        end
    end
    -- Only touch concrete world-map pins. Global templates are shared with
    -- unrelated UI systems, including templates copied by load-on-demand addons.
    PreparePools(true)
    -- AcquirePin calls MarkCanvasDirty after acquiring the first pin, before
    -- OnAcquired and CheckMouseButtonPassthrough. Subsequent pins use pool hooks.
    hooksecurefunc(scroll,"MarkCanvasDirty",function() PreparePools(false) end)
    local events=CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_ENABLED" then guard:Flush()
        else C_Timer.After(0,function() PreparePools(true) end) end
    end)
    self.pinInputEvents=events
end
