local active, cam = false, nil
local heartbeat = 0
local input = {x=0.5,y=0.5,dx=0,dy=0,zoom=0,keys={}}
local click, requestedExit = nil, nil
local scanFailed, routeFailed, overlayFailed = false, false, false
local function safeCall(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end
local route, lastRoute = {}, 0
local lastPins, framePins = 0, {}
local motion = {dx=0,dy=0,panX=0,panY=0,zoom=0}
local session = 0
local spriteNames = { [71]="BARBER", [100]="SHOP",[52]="SHOP",[60]="POLICE",[61]="HOSPITAL",[72]="GARAGE",[73]="CLOTHING",[76]="LOCATION",[110]="LOCATION",[156]="AMMUNATION",[225]="VEHICLE",[280]="BUSINESS",[357]="GARAGE",[361]="SHOP",[475]="MECHANIC"}
local colors = {[1]={240,65,65},[2]={70,220,100},[3]={70,150,255},[5]={250,210,65},[7]={180,100,255},[15]={45,220,235},[17]={255,150,45},[24]={180,245,40}}
local ignoreUntil, pendingRay = 0, nil
local dragX, dragY = nil, nil
local origin, center, height, yaw, tilt, groundTarget
local postals, postalCells = {}, {}
local function applyPostals(raw)
    if type(raw) ~= "string" then return false end
    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= "table" then return false end
    postals, postalCells = {}, {}
    for _,v in ipairs(data) do
        if type(v)=="table" then
            local x,y=tonumber(v.x),tonumber(v.y)
            if x and y and math.abs(x)<20000 and math.abs(y)<20000 and v.code then
                local point={x=x,y=y,code=tostring(v.code):sub(1,12),z=tonumber(v.z) or Config.PostalFallbackZ}
                local key=math.floor(x/500)..":"..math.floor(y/500)
                postalCells[key]=postalCells[key] or {}; table.insert(postalCells[key],point)
                postals[#postals+1]=point
            end
        end
    end
    print(("[rd_3dmap] Loaded %d postal coordinates"):format(#postals))
    return #postals > 0
end
RegisterNetEvent('rd_3dmap:postals:data', function(raw)
    if source ~= 65535 or not Config.Postals.Enabled then return end
    applyPostals(raw)
end)
CreateThread(function()
    if not Config.Postals.Enabled then return end
    local cfg=Config.Postals
    if applyPostals(LoadResourceFile(GetCurrentResourceName(), 'postals.json')) then return end
    if applyPostals(LoadResourceFile(cfg.Resource,cfg.File)) then return end
    while #postals == 0 do
        if #postals>0 then return end
        TriggerServerEvent('rd_3dmap:postals:request')
        Wait(30000)
    end
end)
local postalCandidates, postalAt, postalCenter = {}, 0, nil
local function drawPostals()
    if not Config.Postals.Enabled or #postals == 0 or height>Config.Postals.MaxHeight then return end
    local now=GetGameTimer()
    if not postalCenter or now-postalAt>=750 or #(center-postalCenter)>250 then
        postalCenter=center; postalAt=now; postalCandidates={}
        local cx,cy=math.floor(center.x/500),math.floor(center.y/500)
        local radius=math.ceil(height*1.7/500)
        for ix=cx-radius,cx+radius do for iy=cy-radius,cy+radius do
            for _,p in ipairs(postalCells[ix..":"..iy] or {}) do
                local d=(p.x-center.x)^2+(p.y-center.y)^2
                if d<(height*1.7)^2 then postalCandidates[#postalCandidates+1]={p=p,d=d} end
            end
        end end
        table.sort(postalCandidates,function(a,b) return a.d<b.d end)
    end
    -- Keep world coordinates constant; selection uses world distance, not screen cells.
    for i=1,math.min(#postalCandidates,Config.Postals.MaxVisible) do
        local p=postalCandidates[i].p
        framePins[#framePins+1]={id="postal:"..p.code..":"..p.x..":"..p.y,wx=p.x,wy=p.y,wz=p.z+3.0,postal=p.code}
    end
end
local blips, entities, waypoint = {}, {}, nil
local lastScan, lastFocus, lastEntities = 0, 0, 0
local waypointGroundCheck = 0
local focusCenter
local waypointSetAt = 0
local selectedGps
local walkingDestination, walkingRouteActive = nil, false
local gpsGraceUntil = 0
local function clearWalkingRoute()
    if walkingRouteActive then
        ClearGpsMultiRoute()
        walkingRouteActive = false
    end
end
local function syncWalkingRoute()
    if not walkingDestination then return end
    local wp = GetFirstBlipInfoId(8)
    if not DoesBlipExist(wp) then
        if GetGameTimer() < gpsGraceUntil then return end
        clearWalkingRoute(); walkingDestination = nil; return
    end
    local p = GetBlipInfoIdCoord(wp)
    if math.abs(p.x-walkingDestination.x)>5 or math.abs(p.y-walkingDestination.y)>5 then
        clearWalkingRoute(); walkingDestination = nil; return
    end
    if not Config.WalkingGps then
        clearWalkingRoute(); return
    end
    if not walkingRouteActive then
        StartGpsMultiRoute(Config.WalkingGpsColor, true, true)
        AddPointToGpsMultiRoute(p.x, p.y, walkingDestination.z or 0.0)
        SetGpsMultiRouteRender(true)
        walkingRouteActive = true
    end
end
CreateThread(function()
    while true do
        Wait(500)
        local ok, err = pcall(syncWalkingRoute)
        if not ok and not walkingRouteActive then print("[rd_3dmap] GPS: " .. tostring(err)); Wait(5000) end
    end
end)
local function applyGps(p)
    clearWalkingRoute()
    walkingDestination = p
    gpsGraceUntil = GetGameTimer() + 1500
    SetNewWaypoint(p.x,p.y)
    safeCall(RefreshWaypoint)
    local wp=GetFirstBlipInfoId(8)
    if DoesBlipExist(wp) then
        safeCall(SetBlipRoute,wp,true)
        safeCall(SetBlipRouteColour,wp,15)
    end
end
local function clamp(v,a,b) return math.max(a, math.min(b,v)) end
local function inBounds(p)
    local b=Config.MapBounds
    return p.x>=b.minX and p.x<=b.maxX and p.y>=b.minY and p.y<=b.maxY
end
local function text(x,y,s,scale)
    SetTextFont(0); SetTextScale(0.0,scale or 0.3); SetTextColour(255,255,255,240)
    SetTextCentre(true); SetTextOutline(); BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(s); EndTextCommandDisplayText(x,y)
end
local function close(immediate, back)
    if not active then return end
    selectedGps = nil
    active = false
    session = session + 1
    SetNuiFocus(false,false); SetNuiFocusKeepInput(false); SendNUIMessage({type="close"})
    input = {x=0.5,y=0.5,dx=0,dy=0,zoom=0,keys={}}; click=nil; requestedExit=nil
    pendingRay = nil; dragX, dragY = nil, nil
    ignoreUntil = GetGameTimer() + 700
    RenderScriptCams(false, false, 0, true, true)
    if cam then DestroyCam(cam,false); cam = nil end
    ClearFocus(); focusCenter=nil; postalCenter=nil; postalCandidates={}; blips = {}; entities = {}; waypoint = nil; route = {}; lastRoute = 0
    -- Native waypoint already exists; do not recreate it on close.
    -- Both exit paths return to gameplay; never reopen the satellite map.
end
local function open()
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    origin = GetEntityCoords(ped); center = origin; groundTarget=origin.z
    focusCenter=nil; postalCenter=nil; postalCandidates={}
    height = Config.StartHeight; yaw = 0.0; tilt = 20.0
    session = session + 1
    motion = {dx=0,dy=0,panX=0,panY=0,zoom=0}
    cam = CreateCam('DEFAULT_SCRIPTED_CAMERA',true)
    if not cam or cam == 0 then return end
    SetCamCoord(cam,center.x,center.y,center.z+height)
    SetCamRot(cam,-90.0,0.0,0.0,2); SetCamFov(cam,Config.Fov)
    SetCamActive(cam,true); RenderScriptCams(true,true,Config.Transition,true,true)
    scanFailed,routeFailed,overlayFailed=false,false,false; lastPins=0
    heartbeat = GetGameTimer(); active = true; lastScan = 0; lastFocus = 0; lastEntities = 0
end
-- Full replacement: intercept pause controls before the native map opens.
local openedAt = 0
CreateThread(function()
    while true do
        Wait(0)
        local now = GetGameTimer()
        for _, group in ipairs({0, 2}) do
            DisableControlAction(group, 199, true)
            DisableControlAction(group, 200, true)
        end
        local pause = IsPauseMenuActive()
        if pause then SetPauseMenuActive(false); SetFrontendActive(false) end
        if not active and now > ignoreUntil and not IsNuiFocused() then
            local pressed = IsDisabledControlJustPressed(0,199) or IsDisabledControlJustPressed(0,200)
                or IsDisabledControlJustPressed(2,199) or IsDisabledControlJustPressed(2,200)
            if pause or pressed then
                open()
                if active then
                    openedAt = now
                    SetNuiFocus(true,true); SetNuiFocusKeepInput(false)
                    SendNUIMessage({type="open"})
                end
            end
        end
    end
end)
local function scan()
    local result, seen = {}, {}
    local token = session
    for sprite=1,Config.MaxSprite do
        if sprite % 30 == 0 then Wait(0); if not active or token ~= session then return end end
        local b = GetFirstBlipInfoId(sprite)
        while b ~= 0 and DoesBlipExist(b) and not seen[b] and #result < Config.MaxBlips do
            seen[b] = true
            local displayOK, display = safeCall(GetBlipDisplay, b)
            if sprite ~= 8 and (not displayOK or display == 2 or display == 4 or display == 6 or display == 8 or display == 10) and GetBlipInfoIdType(b) == 4 and GetBlipAlpha(b) > 0  then
                local p = GetBlipInfoIdCoord(b)
                result[#result+1] = {id=b,p=p,sprite=GetBlipSprite(b),color=colors[GetBlipColour(b)] or {235,235,235},colourId=GetBlipColour(b),alpha=GetBlipAlpha(b)}
            end
            b = GetNextBlipInfoId(sprite)
        end
    end
    if active and token == session then blips = result end
end
CreateThread(function()
    while true do
        Wait(200)
        if active and not scanFailed and GetGameTimer()-lastScan>2500 then
            local token = session
            local ok, err = pcall(scan)
            if active and token == session then
                lastScan=GetGameTimer()
                if not ok then print("[rd_3dmap] blip scan: "..tostring(err)) end
            end
        end
    end
end)
local function drawPin(p,label,r,g,b,sprite,id)
    framePins[#framePins+1]={wx=p.x,wy=p.y,wz=p.z+8.0,label=label,r=r,g=g,b=b,sprite=sprite or 8,id=id or 0}
end
-- Sample the engine-calculated road route, never fabricate a straight route.
local function updateRoute()
    route = {}
    if not waypoint or not GetGpsBlipRouteFound() then return end
    local length = GetGpsBlipRouteLength()
    if not length or length <= 0 then return end
    local step = math.max(12.0, length / Config.MaxRoutePoints)
    local function sample(slot)
        local points = {}
        for d=0,length,step do
            local ok,p = GetPosAlongGpsTypeRoute(true,d,slot)
            if not ok or not p then break end
            points[#points+1]=p
        end
        return points
    end
    route=sample(0)
    if #route < 2 then route=sample(1) end
end
local function drawRoute()
    for i=2,#route do
        local a,b=route[i-1],route[i]
        if #(a-center)<height*3 and #(b-a)<250 then
            local dx,dy=b.x-a.x,b.y-a.y
            local len=math.sqrt(dx*dx+dy*dy)
            if len>0.1 then
                local w=clamp(height*0.003,1.2,7.0)
                local x,y=-dy/len*w,dx/len*w
                local az,bz=a.z+2.0,b.z+2.0
                DrawPoly(a.x+x,a.y+y,az,b.x+x,b.y+y,bz,b.x-x,b.y-y,bz,40,220,240,230)
                DrawPoly(a.x+x,a.y+y,az,b.x-x,b.y-y,bz,a.x-x,a.y-y,az,40,220,240,230)
                DrawPoly(b.x-x,b.y-y,bz,b.x+x,b.y+y,bz,a.x+x,a.y+y,az,40,220,240,230)
                DrawPoly(a.x-x,a.y-y,az,b.x-x,b.y-y,bz,a.x+x,a.y+y,az,40,220,240,230)
            end
        end
    end
end
local function removeWaypoint()
    local wp = GetFirstBlipInfoId(8)
    if DoesBlipExist(wp) then safeCall(SetBlipRoute, wp, false) end
    SetWaypointOff()
    clearWalkingRoute()
    walkingDestination = nil
    selectedGps = nil
    waypoint = nil
    pendingRay = nil
    gpsGraceUntil = 0
    waypointSetAt = GetGameTimer()
    route = {}; lastRoute = 0
end
local function clickedWaypoint(c)
    if not waypoint then return false end
    local visible,x,y = GetScreenCoordFromWorldCoord(waypoint.x,waypoint.y,waypoint.z+8.0)
    if not visible then return false end
    local w,h = GetActiveScreenResolution()
    return math.abs((c.x-x)*w)<=24 and math.abs((c.y-y)*h)<=40
end
local function setWaypoint(p)
    selectedGps = p; applyGps(p); waypoint = p; waypointSetAt=GetGameTimer(); route={}; lastRoute=0
    -- Keep camera position when selecting a waypoint; F explicitly centers it.
end
CreateThread(function()
    while true do
        if not active then Wait(250) else
            Wait(0)
            if active then
                local ped = PlayerPedId()
                if IsEntityDead(ped) then close(true) end
            end
            if active then
                local ped = PlayerPedId()
                heartbeat = GetGameTimer()
                DisableAllControlActions(0)
                DisableControlAction(2,199,true)
                DisableControlAction(2,200,true)
                DisableControlAction(2,177,true)
                DisableControlAction(2,322,true)
                local dt = math.min(GetFrameTime(),0.05)
                local mx,my=input.x,input.y
                local previousCenter=center
                local angle=math.rad(yaw)
                local f=vector3(-math.sin(angle),math.cos(angle),0.0)
                local r=vector3(math.cos(angle),math.sin(angle),0.0)
                local keys=input.keys
                local boost=(keys.ShiftLeft or keys.ShiftRight) and Config.ShiftMultiplier or 1.0
                local speed=height*Config.KeyboardSpeed*dt*boost
                if keys.KeyW then center=center+f*speed end
                if keys.KeyS then center=center-f*speed end
                if keys.KeyA then center=center-r*speed end
                if keys.KeyD then center=center+r*speed end
                if keys.KeyQ then tilt=clamp(tilt+45*dt,0,Config.MaxTilt) end
                if keys.KeyE then tilt=clamp(tilt-45*dt,0,Config.MaxTilt) end
                -- Consume input deltas exactly once, easing the residual at render FPS.
                local alpha = 1.0-math.exp(-dt/Config.InputSmoothing)
                local step = {}
                for _,k in ipairs({'dx','dy','panX','panY','zoom'}) do
                    motion[k]=motion[k]+(input[k] or 0); input[k]=0
                    step[k]=motion[k]*alpha; motion[k]=motion[k]-step[k]
                    if math.abs(motion[k])<0.000001 then motion[k]=0 end
                end
                yaw=(yaw-step.dx*Config.RotationSensitivity)%360
                tilt=clamp(tilt+step.dy*Config.TiltSensitivity,0,Config.MaxTilt)
                local rad=math.rad(yaw)
                f=vector3(-math.sin(rad),math.cos(rad),0.0)
                r=vector3(math.cos(rad),math.sin(rad),0.0)
                -- Match screen-space drag to the ground plane at the orbit center.
                local cosine=math.max(0.65,math.cos(math.rad(tilt)))
                local span=2.0*height*math.tan(math.rad(Config.Fov*0.5))/cosine
                local aspect=GetAspectRatio(false)
                center=center-r*step.panX*span*aspect*Config.PanSensitivity*boost
                    +f*step.panY*span/cosine*Config.PanSensitivity*boost
                height=clamp(height*math.exp(step.zoom*Config.ZoomSensitivity),Config.MinHeight,Config.MaxHeight)
                if keys.Space then center=origin; groundTarget=origin.z; height=Config.StartHeight; input.keys.Space=nil end
                if keys.KeyF and waypoint then center=waypoint; groundTarget=waypoint.z; height=Config.MinHeight; input.keys.KeyF=nil end
                local delta=vector3(center.x-previousCenter.x,center.y-previousCenter.y,0.0)
                local maxMove=Config.MaxPanSpeed*dt*boost
                if #delta>maxMove and maxMove>0 then center=previousCenter+delta*(maxMove/#delta) end
                local bounds=Config.MapBounds
                center=vector3(clamp(center.x,bounds.minX,bounds.maxX),clamp(center.y,bounds.minY,bounds.maxY),center.z)
                local now=GetGameTimer()
                if not focusCenter or (now-lastFocus>=Config.FocusInterval and #(center-focusCenter)>=Config.FocusMove) then
                    local found,z=GetGroundZFor_3dCoord(center.x,center.y,1500.0,false)
                    if found then groundTarget=z end
                    SetFocusPosAndVel(center.x,center.y,center.z,0.0,0.0,0.0); lastFocus=now; focusCenter=center
                end
                center=vector3(center.x,center.y,center.z+(groundTarget-center.z)*(1.0-math.exp(-dt/0.2)))
                local offset=math.tan(math.rad(tilt))*height
                angle=math.rad(yaw)
                local target=vector3(center.x+math.sin(angle)*offset,center.y-math.cos(angle)*offset,center.z+height)
                SetCamCoord(cam,target.x,target.y,target.z)
                SetCamRot(cam,tilt-90.0,0.0,yaw,2)
                -- Waypoint selection is independent of optional overlays.
                local ok, err = pcall(function()
                    if pendingRay then
                        local request = pendingRay
                        local state, hit, pos = GetShapeTestResult(request.handle)
                        if state ~= 1 or now >= request.deadline then
                            pendingRay = nil
                            if state == 2 and (hit == true or hit == 1) and inBounds(pos) then
                                setWaypoint(pos)
                            else
                                setWaypoint(request.fallback)
                            end
                        end
                    end
                    if click then
                        local c = click; click = nil; pendingRay = nil
                        if clickedWaypoint(c) then
                            removeWaypoint()
                        else
                        -- Analytic perspective ray from the actual camera transform.
                        local pitch, heading = math.rad(tilt-90.0), math.rad(yaw)
                        local forward = vector3(-math.sin(heading)*math.cos(pitch), math.cos(heading)*math.cos(pitch), math.sin(pitch))
                        local right = vector3(math.cos(heading), math.sin(heading), 0.0)
                        local up = vector3(math.sin(heading)*math.sin(pitch), -math.cos(heading)*math.sin(pitch), math.cos(pitch))
                        local scale = math.tan(math.rad(Config.Fov*0.5))
                        local direction = forward + right*((c.x*2-1)*scale*GetAspectRatio(false)) + up*((1-c.y*2)*scale)
                        if direction.z < -0.01 then
                            local plane = center.z
                            local point
                            for i=1,3 do
                                point = target + direction*((plane-target.z)/direction.z)
                                local found,z = GetGroundZFor_3dCoord(point.x,point.y,1500.0,false)
                                if not found or math.abs(z-plane)<0.5 then break end
                                plane=z
                            end
                            point = target + direction*((plane-target.z)/direction.z)
                            if inBounds(point) then
                                local finish = target + direction*12000.0
                                local rayOK, handle = safeCall(StartShapeTestLosProbe,target.x,target.y,target.z,finish.x,finish.y,finish.z,1,ped,7)
                                if rayOK and handle and handle~=0 then
                                    pendingRay={handle=handle,fallback=point,deadline=now+350}
                                else setWaypoint(point) end
                            end
                        end
                        end -- waypoint toggle or placement
                    end
                end)
                if not ok then pendingRay=nil; print('[rd_3dmap] waypoint: '..tostring(err)) end
                framePins={}
                local renderOK,renderError=pcall(function()
                if Config.HideDynamicEntities then
                    if now-lastEntities>250 then entities={GetGamePool('CPed'),GetGamePool('CVehicle')}; lastEntities=now end
                    local ownVehicle=GetVehiclePedIsIn(ped,false)
                    for _,pool in ipairs(entities) do for _,e in ipairs(pool) do if e ~= ped and e ~= ownVehicle and DoesEntityExist(e) then SetEntityLocallyInvisible(e) end end end
                end
                HideHudAndRadarThisFrame()
                local sendPins=now-lastPins>=Config.PinInterval
                if sendPins then
                    for _,b in ipairs(blips) do
                        if DoesBlipExist(b.id) and #(b.p-center)<height*2.5 then
                            framePins[#framePins+1]={wx=b.p.x,wy=b.p.y,wz=b.p.z+8.0,sprite=b.sprite,id=b.id,colourId=b.colourId,alpha=b.alpha,name=spriteNames[b.sprite] or ("BLIP "..b.sprite)}
                        end
                    end
                    drawPostals()
                end
                local wp=GetFirstBlipInfoId(8)
                if DoesBlipExist(wp) and now-waypointSetAt>500 then
                    local p=GetBlipInfoIdCoord(wp)
                    if not waypoint or #(vector2(p.x,p.y)-vector2(waypoint.x,waypoint.y))>2 then
                        waypoint=vector3(p.x,p.y,math.abs(p.z)>1.0 and p.z or center.z)
                        waypointGroundCheck=0
                    end
                    if now-waypointGroundCheck>5000 and #(waypoint-center)<500 then
                        waypointGroundCheck=now
                        local found,z=GetGroundZFor_3dCoord(waypoint.x,waypoint.y,1500.0,false)
                        if found then waypoint=vector3(waypoint.x,waypoint.y,z) end
                    end
                elseif now-waypointSetAt>1500 then waypoint=nil; selectedGps=nil; route={} end
                if waypoint then
                    if sendPins then drawPin(waypoint,'WAYPOINT',190,85,255,8,-1) end
                    DrawMarker(1,waypoint.x,waypoint.y,waypoint.z+0.5,0.0,0.0,0.0,0.0,0.0,0.0,18.0,18.0,160.0,160,55,255,190,false,false,2,false,nil,nil,false)
                end
                if not routeFailed then
                    local ok, err = pcall(function()
                        if now-lastRoute>3000 then updateRoute(); lastRoute=now end
                        drawRoute()
                    end)
                    if not ok then routeFailed=true; route={}; print("[rd_3dmap] 3D GPS disabled: "..tostring(err)) end
                end
                end)
                if not renderOK and not overlayFailed then overlayFailed=true; print("[rd_3dmap] overlay: "..tostring(renderError)) end
                if now-lastPins>=Config.PinInterval then SendNUIMessage({type="pins",pins=framePins}); lastPins=now end
                -- Small camera-only packet at game frame rate; NUI projects cached world anchors.
                SendNUIMessage({type="camera",x=target.x,y=target.y,z=target.z,yaw=yaw,tilt=tilt,fov=Config.Fov,aspect=GetAspectRatio(false)})
                if requestedExit then close(false,requestedExit=='back') end

            end
        end
    end
end)
-- Independent recovery: runs even if the rendering thread crashes.
CreateThread(function()
    while true do
        Wait(0)
        if active then
            local now = GetGameTimer()
            local exit = IsControlJustPressed(0,200) or IsDisabledControlJustPressed(0,200)
                or IsControlJustPressed(2,200) or IsDisabledControlJustPressed(2,200)
                or IsControlJustPressed(0,322) or IsDisabledControlJustPressed(0,322)
            if now-heartbeat > 1000 then
                print('[rd_3dmap] Render thread stalled; restoring gameplay.')
                close(true)
            elseif now-openedAt > 350 and exit then
                close(true)
            end
        end
    end
end)
AddEventHandler('onResourceStop',function(name) if name==GetCurrentResourceName() then close(true); clearWalkingRoute(); walkingDestination = nil end end)

RegisterNUICallback('mapInput',function(d,cb)
    if active then
        input.x=clamp(tonumber(d.x) or input.x,0,1); input.y=clamp(tonumber(d.y) or input.y,0,1)
        input.dx=clamp(input.dx+(tonumber(d.dx) or 0),-1,1); input.dy=clamp(input.dy+(tonumber(d.dy) or 0),-1,1)
        input.panX=clamp((input.panX or 0)+(tonumber(d.panX) or 0),-1,1); input.panY=clamp((input.panY or 0)+(tonumber(d.panY) or 0),-1,1)
        input.zoom=clamp(input.zoom+(tonumber(d.zoom) or 0),-5,5)
        if type(d.keys)=='table' then input.keys=d.keys end
        if d.click then click={x=input.x,y=input.y} end
    end
    cb({ok=true})
end)
RegisterNUICallback('mapExit',function(d,cb)
    cb({ok=true}); if active then close(true,d.back==true) end
end)
