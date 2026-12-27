local _, Maps = ...

-- Forever's native zoom fields are also consumed by protected quest pins.
-- Even out-of-combat addon pan calls can contaminate later combat updates.
-- Experimental Forever zoom requires the deferred marker input guard.
function Maps:ClearExtraZoom()
    self.extraZoomScale=nil
    self.wheelX,self.wheelY=nil,nil
end

function Maps:CaptureViewportInputs(stage)
    if type(issecurevariable)~="function" then return end
    local scroll=self.map and self.map.ScrollContainer
    if not scroll then return end
    local rows=self.viewportInputRows or {}
    self.viewportInputRows=rows
    if #rows>=2 then return end
    local fields={}
    for _,key in ipairs({"mapID","baseScale","GetWidth","GetHeight","CreateZoomLevels",
        "OnCanvasSizeChanged","ResetZoom","InstantPanAndZoom"}) do
        local secure,owner=issecurevariable(scroll,key)
        fields[#fields+1]=key.."="..(secure and "secure" or tostring(owner or "unsafe"))
    end
    rows[#rows+1]=stage.." inputs: "..table.concat(fields,", ")
end

function Maps:CanUseMapInCombat()
    if not (InCombatLockdown and InCombatLockdown()) then return true end
    if not self.map or not (PatchTools and (PatchTools.isClassicEra or (PatchTools.isForever and self.pinInputGuard))) then return false end
    -- Switching the whole frame style still waits until combat ends.
    if self.customFrame and (self.customControlsPlaced==true)~=(self:UseCustomFrame()==true) then return false end
    for _,frame in ipairs({self.map,self.map.ScrollContainer,self.map:GetCanvas()}) do
        if frame.IsProtected and frame:IsProtected() then return false end
    end
    return true
end

-- Inspect ownership only; never repair or overwrite Blizzard state here.
function Maps:CaptureScrollSecurity(stage)
    if not (self.scrollSecurityEnabled or self.scrollSecurityStartup) or type(issecurevariable)~="function" then return end
    local scroll=self.map and self.map.ScrollContainer
    if not scroll then return end
    local unsafe={}
    for _,key in ipairs({"currentScale","targetScale","currentScrollX","currentScrollY","targetScrollX","targetScrollY","zoomLevels"}) do
        local secure,owner=issecurevariable(scroll,key)
        if not secure then unsafe[#unsafe+1]=key.." ("..tostring(owner or "?")..")" end
    end
    local state=#unsafe>0 and table.concat(unsafe,", ") or "secure"
    local rows=self.scrollSecurityRows or {}
    self.scrollSecurityRows=rows
    if state~=self.scrollSecurityLast then
        self.scrollSecurityLast=state
        if #rows<24 then rows[#rows+1]=stage..": "..state end
        if #unsafe>0 and not self.scrollSecurityOrigin and type(debugstack)=="function" then
            -- Record the first observed transition's caller chain, not a claim
            -- that this post-hook is the original taint write.
            self.scrollSecurityOrigin={stage=stage,stack=debugstack(3,12,0)}
        end
    end
end

function Maps:StartScrollSecurity()
    -- Capture from attachment, before our first layout. This is a bounded,
    -- read-only history; it does not print or write native canvas fields.
    if self.scrollSecurityStarted then return end
    self.scrollSecurityStarted=true
    self.scrollSecurityStartup=true
    self:InstallScrollSecurityHooks(self.map and self.map.ScrollContainer)
    self:CaptureScrollSecurity("before addon setup")
    self:CaptureViewportInputs("before addon setup")
end

function Maps:ToggleScrollSecurity()
    self.scrollSecurityEnabled=not self.scrollSecurityEnabled
    -- Keep the startup evidence when the user first enables diagnosis.
    if not self.scrollSecurityStartup and self.scrollSecurityEnabled then
        self.scrollSecurityRows={}; self.scrollSecurityLast=nil
        self.scrollSecurityOrigin=nil
    end
    self.scrollSecurityStartup=nil
    self:CaptureScrollSecurity("enabled")
    PatchTools:Print("Maps scroll diagnosis: "..(self.scrollSecurityEnabled and "on" or "off"))
end

function Maps:BuildScrollSecurityOrigin()
    local origin=self.scrollSecurityOrigin
    if not origin then return "Maps: no unsafe transition captured yet." end
    return "First observed transition: "..origin.stage.."\n"..origin.stack
end

function Maps:ShowDiagnosticText(text)
    local PT=PatchTools
    if PT.copyReportAPI and PT.OpenDebugReport then PT:OpenDebugReport(text)
    else for line in text:gmatch("[^\r\n]+") do PT:Print(line) end end
end

function Maps:PrintScrollSecurityOrigin()
    self:ShowDiagnosticText(self:BuildScrollSecurityOrigin())
end

function Maps:CallMapFunction(fn,...)
    -- securecallfunction does not grant combat permission. Call ordinary map
    -- operations directly only after checking the actual frame protection.
    if InCombatLockdown and InCombatLockdown() then return fn(...) end
    if securecallfunction then
        self:CaptureScrollSecurity("before native operation")
        local function After(...)
            self:CaptureScrollSecurity("after native operation")
            return ...
        end
        return After(securecallfunction(fn,...))
    end
    return fn(...)
end

-- These post-hooks observe transitions only. They neither repair native
-- state nor prove which earlier statement first wrote a tainted value.
function Maps:InstallScrollSecurityHooks(scroll)
    if not scroll or type(hooksecurefunc)~="function" then return end
    self.scrollSecurityHooks=self.scrollSecurityHooks or {}
    local installed=self.scrollSecurityHooks[scroll]
    if not installed then installed={}; self.scrollSecurityHooks[scroll]=installed end
    for _,method in ipairs({"CreateZoomLevels","ResetZoom","InstantPanAndZoom","OnCanvasSizeChanged"}) do
        if not installed[method] and type(scroll[method])=="function" then
            local stage="after native "..method
            hooksecurefunc(scroll,method,function()
                self:CaptureScrollSecurity(stage)
            end)
            installed[method]=true
        end
    end
end

local function positiveScale(value)
    return not (issecretvalue and issecretvalue(value)) and type(value)=="number"
        and value>0 and value<math.huge
end

-- Only plain coordinates on the player's displayed zone can drive the viewport.
function Maps:PlayerZoomPosition(scroll)
    if self.followPaused or InCombatLockdown() or not self.map:IsShown()
        or (PatchTools.isForever and not self.pinInputGuard)
        or (self.placeView and self.placeView:IsShown())
        or self.map:IsProtected() or scroll:IsProtected() or self.map:GetCanvas():IsProtected()
        or not C_Map or type(C_Map.GetPlayerMapPosition)~="function" then return end
    local id=self.map:GetMapID()
    if not id or id~=self:GetPlayerMapID() then return end
    local position=C_Map.GetPlayerMapPosition(id,"player")
    if not position then return end
    local x,y=position:GetXY()
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return end
    if type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1 then return x,y end
end

local function setPlayerPan(maps,scroll,x,y)
    -- SetPanTarget stores raw coordinates. Keep the viewport inside the map
    -- when the player approaches an edge.
    if type(scroll.scrollXExtentsMin)=="number" and type(scroll.scrollXExtentsMax)=="number" then
        x=math.max(scroll.scrollXExtentsMin,math.min(scroll.scrollXExtentsMax,x))
    end
    if type(scroll.scrollYExtentsMin)=="number" and type(scroll.scrollYExtentsMax)=="number" then
        y=math.max(scroll.scrollYExtentsMin,math.min(scroll.scrollYExtentsMax,y))
    end
    maps:CallMapFunction(scroll.SetPanTarget,scroll,x,y)
    if maps.db.mapTrace and type(scroll.targetScrollX)=="number" and type(scroll.targetScrollY)=="number" then
        maps:CheckMap("PlayerFollow",math.abs(scroll.targetScrollX-x)<.0001 and math.abs(scroll.targetScrollY-y)<.0001)
    end
end

-- The XML wheel handler can snap to a native level before our post-hook.
-- Keep the last displayed center in addon state, including manual pans.
local function rememberCenter(maps,scroll)
    if maps.extraZoomScale and scroll:GetCanvasScale()==maps.extraZoomScale then
        maps.wheelX,maps.wheelY=scroll:GetNormalizedHorizontalScroll(),scroll:GetNormalizedVerticalScroll()
    end
end

local function applyCenter(maps,scroll,scale,x,y)
    -- Era ignores ignoreScaleRatio. Seed both pan endpoints so native
    -- interpolation leaves the requested center intact at any zoom ratio.
    if not PatchTools.isForever and type(scroll.MarkCanvasDirty)=="function"
        and type(scroll.GetCurrentScrollX)=="function" and type(scroll.GetCurrentScrollY)=="function"
        and type(scroll.SetPanTarget)=="function" then
        maps:CallMapFunction(scroll.SetPanTarget,scroll,scroll:GetCurrentScrollX(),scroll:GetCurrentScrollY())
        maps:CallMapFunction(scroll.MarkCanvasDirty,scroll)
        maps:CallMapFunction(scroll.SetPanTarget,scroll,x,y)
    end
    maps:CallMapFunction(scroll.InstantPanAndZoom,scroll,scale,x,y,true)
end

local function coordinate(v)
    return not (issecretvalue and issecretvalue(v)) and type(v)=="number" and v>=0 and v<=1
end

-- Save the displayed center only once the wheel's target scale has settled.
-- A native reset to fit while closing must not replace the last zoomed view.
local function saveCenter(maps,scroll)
    if not maps.db.rememberZoom or InCombatLockdown() or maps.zoomRestoreTicket
        or (PatchTools.isForever and not maps.pinInputGuard)
        or (maps.placeView and maps.placeView:IsShown()) then return end
    local id=maps.map:GetMapID()
    local saved=maps.windowDB.zoomByMap
    local ratio=saved and saved[id]
    local first=type(scroll.zoomLevels)=="table" and scroll.zoomLevels[1]
    if not positiveScale(ratio) or ratio<=1 or not first or not positiveScale(first.scale) then return end
    local scale=scroll:GetCanvasScale()
    if not positiveScale(scale) or math.abs(scale/first.scale-ratio)>.0001 then return end
    local x,y=scroll:GetNormalizedHorizontalScroll(),scroll:GetNormalizedVerticalScroll()
    if coordinate(x) and coordinate(y) then
        maps.windowDB.lastViewport={id=id,ratio=ratio,x=x,y=y}
    end
end

function Maps:InstallPlayerPan(scroll)
    local downX,downY,elapsed
    local function CheckDrag()
        if downX then
            local x,y=GetCursorPosition()
            if math.abs(x-downX)>4 or math.abs(y-downY)>4 then
                self.followPaused=true
                downX,downY=nil,nil
            end
        end
    end
    scroll:HookScript("OnMouseDown",function(_,button)
        if button=="LeftButton" and (self.db.followPlayer or self.db.centerOnZoom) then
            downX,downY=GetCursorPosition()
        end
    end)
    scroll:HookScript("OnMouseUp",function(_,button)
        if button=="LeftButton" then
            CheckDrag()
            downX,downY=nil,nil
            rememberCenter(self,scroll)
            saveCenter(self,scroll)
        end
    end)
    self.map:HookScript("OnHide",function()
        saveCenter(self,scroll)
        self.followPaused,self.followLastX=nil,nil
        downX,downY=nil,nil
    end)
    -- A child frame stops ticking when the map is closed.
    local driver=CreateFrame("Frame",nil,scroll)
    elapsed=0
    driver:SetScript("OnUpdate",function(_,dt)
        if downX then CheckDrag(); return end
        if not self.db.followPlayer or self.followPaused then return end
        elapsed=elapsed+dt
        if elapsed<.15 then return end
        elapsed=0
        local first=scroll.zoomLevels and scroll.zoomLevels[1]
        if not first or InCombatLockdown() then return end
        rememberCenter(self,scroll)
        local scale=scroll:GetCanvasScale()
        if not positiveScale(scale) or scale<=first.scale+.000001 then self.followLastX=nil; return end
        local x,y=self:PlayerZoomPosition(scroll)
        if not x then self.followLastX=nil; return end
        local id=self.map:GetMapID()
        if self.followLastX==x and self.followLastY==y and self.followMap==id and self.followScale==scale then return end
        self.followLastX,self.followLastY,self.followMap,self.followScale=x,y,id,scale
        setPlayerPan(self,scroll,x,y)
    end)
    self.playerPanDriver=driver
end

function Maps:RememberZoom(scroll)
    self.zoomRestoreTicket=nil
    if not self.db.rememberZoom or (PatchTools.isForever and not self.pinInputGuard) then return end
    local id=self.map:GetMapID()
    local first=scroll.zoomLevels and scroll.zoomLevels[1]
    if not id or not first or not positiveScale(first.scale) then return end
    local scale=self.zoomDiagnostics.reason=="applied" and self.zoomDiagnostics.target
    if not positiveScale(scale) then
        scale=scroll.targetScale
        if not positiveScale(scale) then scale=scroll:GetCanvasScale() end
    end
    if not positiveScale(scale) then return end
    local saved=self.windowDB.zoomByMap
    if type(saved)~="table" then saved={}; self.windowDB.zoomByMap=saved end
    saved[id]=scale/first.scale
    self.windowDB.lastViewport=nil
    saveCenter(self,scroll)
end

function Maps:QueueRememberedZoom(fit)
    self.zoomRestoreTicket=nil
    local saved=self.windowDB.zoomByMap
    if (not fit and (not self.db.rememberZoom or type(saved)~="table")) or InCombatLockdown()
        or not self.map:IsShown() then return end
    local id=self.map:GetMapID()
    local ratio=fit and 1 or saved[id]
    if not positiveScale(ratio) then return end
    local ticket={}
    self.zoomRestoreTicket=ticket
    C_Timer.After(0,function()
        if self.zoomRestoreTicket~=ticket then return end
        self.zoomRestoreTicket=nil
        if (not fit and not self.db.rememberZoom) or InCombatLockdown() or not self.map:IsShown()
            or self.map:GetMapID()~=id or self.resetViewPending
            or (self.placeView and self.placeView:IsShown()) then return end
        if PatchTools.isForever and not self.pinInputGuard then return end
        local scroll=self.map.ScrollContainer
        if self.map:IsProtected() or scroll:IsProtected() or self.map:GetCanvas():IsProtected() then return end
        local first=scroll.zoomLevels and scroll.zoomLevels[1]
        if not first or not positiveScale(first.scale) then return end
        if fit then
            self:ClearExtraZoom()
            self:CallMapFunction(scroll.InstantPanAndZoom,scroll,first.scale,.5,.5,true)
            if self.db.mapTrace then self:CheckMap("ParentFit",math.abs(scroll:GetCanvasScale()-first.scale)<.0001) end
            return
        end
        local maximum=scroll:GetScaleForMaxZoom()
        if not positiveScale(maximum) then return end
        local target=math.max(first.scale,math.min(first.scale*ratio,maximum*(self.db.extendedZoom and 4 or 1)))
        local view=self.windowDB.lastViewport
        local x,y
        if type(view)=="table" and view.id==id and view.ratio==ratio and coordinate(view.x) and coordinate(view.y) then
            x,y=view.x,view.y
        end
        local sameScale=math.abs(target-scroll:GetCanvasScale())<.000001
        if self.db.followPlayer or (self.db.centerOnZoom and not x) then
            local px,py=self:PlayerZoomPosition(scroll)
            if px and sameScale and self.db.followPlayer then return end -- follow driver handles pan
            if px then x,y=px,py end
        end
        local cx,cy=scroll:GetNormalizedHorizontalScroll(),scroll:GetNormalizedVerticalScroll()
        if not coordinate(cx) or not coordinate(cy) then cx,cy=.5,.5 end
        if sameScale and
            (not x or (math.abs(cx-x)<.00001 and math.abs(cy-y)<.00001)) then return end
        applyCenter(self,scroll,target,x or cx,y or cy)
        if self.db.mapTrace then self:CheckMap("ZoomRestore",math.abs(scroll:GetCanvasScale()-target)<.0001) end
        self.extraZoomScale=self.db.extendedZoom and target>first.scale and target or nil
        rememberCenter(self,scroll)
    end)
end

function Maps:InstallZoom(scroll)
    if not scroll or type(scroll.OnMouseWheel) ~= "function"
        or type(scroll.InstantPanAndZoom) ~= "function" then return end
    self:InstallPlayerPan(scroll)
    self:InstallScrollSecurityHooks(scroll)
    self.zoomDiagnostics={calls=0,reason="ready"}
    -- Registering a script alone does not guarantee the frame receives wheels.
    scroll:EnableMouseWheel(true)
    -- Native navigation runs before the mouse-up hook. Only a map change
    -- during this gesture should bypass the saved zoom for its destination.
    scroll:HookScript("OnMouseDown",function(_,button)
        self.rightClickOrigin=button=="RightButton" and self.map:GetMapID() or nil
    end)
    self.map:HookScript("OnHide",function() self.rightClickOrigin=nil; self.mapChangeTicket=nil; self.fitMapID=nil end)
    scroll:HookScript("OnMouseUp",function(_,button)
        if button=="RightButton" then
            if not (IsControlKeyDown and IsControlKeyDown()) then self:ClearExtraZoom() end
            self.rightClickOrigin=nil
        end
    end)
    -- Use the native pan/zoom operation; never replace methods or extend the
    -- zoomLevels table shared with protected map pins.
    -- XML already holds the original method as its event handler. Hook the
    -- actual script so hardware wheel events reach us on every map type.
    scroll:HookScript("OnMouseWheel", function(_, delta)
        self.mapChangeTicket=nil; self.fitMapID=nil
        self:CaptureScrollSecurity("wheel entry")
        local diagnostic=self.zoomDiagnostics
        diagnostic.calls=diagnostic.calls+1
        diagnostic.delta=delta
        if PatchTools and PatchTools.isForever and not self.pinInputGuard then
            diagnostic.reason="native-only"
            diagnostic.target,diagnostic.after=nil,nil
            return
        end
        if not self.db.extendedZoom then
            diagnostic.reason="disabled"
            if self.db.centerOnZoom and delta>0 then
                local x,y=self:PlayerZoomPosition(scroll)
                if x then setPlayerPan(self,scroll,x,y) end
            end
            return
        end
        local foreverZoom=PatchTools and PatchTools.isForever and self.pinInputGuard
            and not self.map:IsProtected() and not scroll:IsProtected()
        if not self:CanUseMapInCombat() and not foreverZoom then diagnostic.reason="combat-protected"; return end
        if type(delta)~="number" or delta==0 then diagnostic.reason="invalid-delta"; return end
        if type(scroll.zoomLevels)~="table" or #scroll.zoomLevels==0 then diagnostic.reason="no-levels"; return end
        local maximum = scroll:GetScaleForMaxZoom()
        local scale = self.extraZoomScale or scroll:GetCanvasScale()
        local minimum=scroll.zoomLevels[1].scale
        diagnostic.scale,diagnostic.maximum,diagnostic.minimum=scale,maximum,minimum
        -- At the lower limit no zoom remains to apply. Repeating Era's native
        -- pan/clamp at the same scale can alternate its letterboxed edges.
        -- Check the native scale too: an extra zoom may still need restoring
        -- after the original wheel handler has changed the canvas scale.
        if delta<0 and scale<=minimum+.000001 and scroll:GetCanvasScale()<=minimum+.000001 then
            self.extraZoomScale=nil
            diagnostic.reason,diagnostic.target,diagnostic.after="minimum",minimum,scroll:GetCanvasScale()
            return
        end
        -- Own the full enabled zoom range. Waiting for native maximum leaves
        -- maps with inactive native wheel zoom permanently stuck at minimum.
        local target = math.max(minimum, math.min(maximum * 4, scale * 1.25 ^ delta))
        local x, y = .5, .5
        if scroll.GetNormalizedHorizontalScroll then
            x, y = scroll:GetNormalizedHorizontalScroll(), scroll:GetNormalizedVerticalScroll()
        end
        local nativeX,nativeY=x,y
        if scroll.GetCursorPosition and scroll.Child then
            local cx, cy = scroll:GetCursorPosition()
            local left, top = scroll.Child:GetLeft(), scroll.Child:GetTop()
            local current = scroll:GetCanvasScale()
            if cx and cy and left and top and current > 0 then
                x = scroll:NormalizeHorizontalSize(cx / current - left)
                y = scroll:NormalizeVerticalSize(top - cy / current)
            end
        end
        diagnostic.reason,diagnostic.target="applied",target
        local px,py
        if target>minimum and (self.db.centerOnZoom or self.db.followPlayer) then px,py=self:PlayerZoomPosition(scroll) end
        local current=scroll:GetCanvasScale()
        if px then
            self:CallMapFunction(scroll.InstantPanAndZoom,scroll,target,px,py,true)
        elseif target>minimum and self.extraZoomScale and self.wheelX and self.wheelY
            and math.abs(current-scale)>.000001 then
            -- Cursor offset in canvas units scales inversely with zoom.
            -- Undo the native intermediate step before anchoring the new view.
            local factor=current/scale-current/target
            applyCenter(self,scroll,target,self.wheelX+(x-nativeX)*factor,self.wheelY+(y-nativeY)*factor)
        else
            self:CallMapFunction(scroll.InstantPanAndZoom,scroll,target,x,y,false)
        end
        self.extraZoomScale = target > minimum + .000001 and target or nil
        rememberCenter(self,scroll)
        diagnostic.after=scroll:GetCanvasScale()
        if self.db.mapTrace then self:CheckMap("Zoom",positiveScale(diagnostic.after) and math.abs(diagnostic.after-target)<.0001) end
    end)
    scroll:HookScript("OnMouseWheel",function() self:TraceMapStep("Wheel"); self:RememberZoom(scroll) end)
end

function Maps:ZoomSettingsChanged()
    self:ClearExtraZoom()
    if not self.db.extendedZoom then self.resetViewPending = true end
    self:Refresh()
end

function Maps:BuildZoomStatus()
    local lines={}
    local function Add(text) lines[#lines+1]=text end
    local scroll=self.map and self.map.ScrollContainer
    local diagnostic=self.zoomDiagnostics or {}
    local ready=scroll and type(scroll.zoomLevels)=="table" and #scroll.zoomLevels>0
    local function Read(method)
        if not scroll or type(scroll[method])~="function" then return "?" end
        local ok,value=pcall(scroll[method],scroll)
        return ok and tostring(value) or "?"
    end
    for _,row in ipairs(self.scrollSecurityRows or {}) do Add(row) end
    for _,row in ipairs(self.viewportInputRows or {}) do Add(row) end
    Add("Maps "..self.version.."; extra="..tostring(self.db.extendedZoom)
        .."; combat="..tostring(InCombatLockdown and InCombatLockdown() or false)
        .."; wheel="..Read("IsMouseWheelEnabled"))
    Add("Native method barrier="..tostring(type(securecallmethod)=="function"))
    Add("Deferred pin input="..tostring(self.pinInputGuard~=nil).."; pending="..tostring(self.pinInputGuard and self.pinInputGuard:PendingCount() or 0))
    Add(self:BuildRevealStatus())
    Add("Map="..tostring(self.map and self.map:GetMapID()).."; levels="..tostring(ready and #scroll.zoomLevels or 0)
        .."; scale="..(ready and Read("GetCanvasScale") or "?")
        .."; max="..(ready and Read("GetScaleForMaxZoom") or "?")
        .."; nativeTarget="..tostring(scroll and scroll.targetScale)
        .."; mode="..tostring(scroll and scroll.mouseWheelZoomMode))
    if scroll then
        Add("Window="..tostring(self.map:GetWidth()).."x"..tostring(self.map:GetHeight())
            .."; viewport="..tostring(scroll:GetWidth()).."x"..tostring(scroll:GetHeight())
            .."; protected="..tostring(self.map:IsProtected()).."/"..tostring(scroll:IsProtected()))
    end
    Add("Wheel events="..tostring(diagnostic.calls or 0).."; result="..tostring(diagnostic.reason)
        .."; delta="..tostring(diagnostic.delta).."; target="..tostring(diagnostic.target)
        .."; after="..tostring(diagnostic.after))
    if self.BuildPlaceStatus then Add(self:BuildPlaceStatus()) end
    lines[#lines+1]=self:BuildScrollSecurityOrigin()
    return table.concat(lines,"\n")
end

function Maps:PrintZoomStatus()
    self:ShowDiagnosticText(self:BuildZoomStatus())
end
