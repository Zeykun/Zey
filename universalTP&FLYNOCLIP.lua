-- ZEYKUN WAYPOINT TP + FLY + NOCLIP V1.1
-- Added draggable Quick Waypoint mini panel + inline saved-route picker (no preset-list page).
-- Fondasi waypoint: ZeykunWP V26 (record Pos/Mode/Part, marker lifecycle, refresh)
-- Sistem gerak Run/Loncat diganti TP/Fly. Save slot lokal Delta.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

for _, name in ipairs({"ZeykunWP","ZeykunJalur","ZeykunQuickWaypoint"}) do
    local old = pg:FindFirstChild(name)
    if old then old:Destroy() end
end

local SAVE_FILE = "Zeykun_TP_Fly_Waypoints.json"
local WPs = {} -- Each waypoint owns Pos, Part, and stable Id.
local nextId = 0
local Playing, Paused, Loop = false, false, false
local FlyEnabled, NoclipEnabled = false, false
local FlySpeed, LoopDelay, Mode = 60, 1, "TP"
local HideMarkers = false
local selected = 1
local bodyVelocity, bodyGyro, flyConnection, noclipConnection
local savedWalkSpeed = 16
local touchMove = {Forward=false, Back=false, Left=false, Right=false, Up=false, Down=false}
local collisionCache = {}

local function characterParts()
    local char = player.Character
    if not char then return end
    return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end
local function stopRoute()
    Playing, Paused = false, false
end

-- UI helpers
local gui = Instance.new("ScreenGui")
gui.Name = "ZeykunWP"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 999; gui.Parent = pg
local frame = Instance.new("Frame", gui)
frame.Size = UDim2.new(0,390,0,360); frame.Position = UDim2.new(.5,-195,.5,-180)
frame.BackgroundColor3 = Color3.fromRGB(20,22,28); frame.Active = true
Instance.new("UICorner",frame).CornerRadius = UDim.new(0,10)
local stroke = Instance.new("UIStroke",frame); stroke.Color = Color3.fromRGB(65,75,95); stroke.Thickness = 1.2
local title = Instance.new("TextLabel",frame)
title.Size=UDim2.new(1,-58,0,30); title.Position=UDim2.new(0,10,0,0); title.BackgroundTransparency=1
title.Text="ZEYKUN WAYPOINT | TP + FLY"; title.TextColor3=Color3.fromRGB(110,240,170); title.Font=Enum.Font.GothamBold; title.TextSize=13; title.TextXAlignment=Enum.TextXAlignment.Left
local minBtn=Instance.new("TextButton",frame); minBtn.Size=UDim2.new(0,40,0,26); minBtn.Position=UDim2.new(1,-48,0,2); minBtn.Text="-"; minBtn.Font=Enum.Font.GothamBold; minBtn.TextSize=16; minBtn.TextColor3=Color3.new(1,1,1); minBtn.BackgroundColor3=Color3.fromRGB(58,66,84); Instance.new("UICorner",minBtn).CornerRadius=UDim.new(0,6)
local function button(parent,x,y,w,h,txt,color)
    local b=Instance.new("TextButton",parent); b.Size=UDim2.new(w,0,0,h); b.Position=UDim2.new(x,0,0,y); b.Text=txt; b.Font=Enum.Font.GothamBold; b.TextSize=12; b.TextColor3=Color3.new(1,1,1); b.BackgroundColor3=color; Instance.new("UICorner",b).CornerRadius=UDim.new(0,6); return b
end
local function label(parent,x,y,w,h,txt,color)
    local l=Instance.new("TextLabel",parent); l.Size=UDim2.new(w,0,0,h); l.Position=UDim2.new(x,0,0,y); l.BackgroundTransparency=1; l.Text=txt; l.TextColor3=color or Color3.new(1,1,1); l.Font=Enum.Font.GothamBold; l.TextSize=12; l.TextXAlignment=Enum.TextXAlignment.Left; l.TextTruncate=Enum.TextTruncate.AtEnd; return l
end
local function textbox(parent,x,y,w,h,placeholder)
    local t=Instance.new("TextBox",parent); t.Size=UDim2.new(w,0,0,h); t.Position=UDim2.new(x,0,0,y); t.BackgroundColor3=Color3.fromRGB(35,40,52); t.Text=""; t.PlaceholderText=placeholder; t.PlaceholderColor3=Color3.fromRGB(150,155,170); t.TextColor3=Color3.new(1,1,1); t.Font=Enum.Font.GothamBold; t.TextSize=13; t.ClearTextOnFocus=false; Instance.new("UICorner",t).CornerRadius=UDim.new(0,6); return t
end
local pages={}
for i=1,4 do local p=Instance.new("Frame",frame); p.Size=UDim2.new(1,0,1,-30); p.Position=UDim2.new(0,0,0,30); p.BackgroundTransparency=1; p.Visible=(i==1); pages[i]=p end
local function openPage(n) for i,p in ipairs(pages) do p.Visible=(i==n) end end

-- Quick Waypoint mini panel: independent from the main window and usable while exploring.
local quick = Instance.new("Frame",gui)
quick.Name="QuickWaypointPanel"; quick.Size=UDim2.new(0,178,0,112); quick.Position=UDim2.new(0,12,1,-132)
quick.BackgroundColor3=Color3.fromRGB(20,22,28); quick.Active=true; quick.ZIndex=20
Instance.new("UICorner",quick).CornerRadius=UDim.new(0,9)
local quickStroke=Instance.new("UIStroke",quick); quickStroke.Color=Color3.fromRGB(65,75,95); quickStroke.Thickness=1
local quickHead=Instance.new("TextButton",quick); quickHead.Size=UDim2.new(1,0,0,27); quickHead.Position=UDim2.new(0,0,0,0)
quickHead.BackgroundColor3=Color3.fromRGB(35,43,56); quickHead.Text="WAYPOINT CEPAT  •  GESER"
quickHead.TextColor3=Color3.fromRGB(110,240,170); quickHead.Font=Enum.Font.GothamBold; quickHead.TextSize=10; quickHead.ZIndex=21
Instance.new("UICorner",quickHead).CornerRadius=UDim.new(0,8)
local quickCount=Instance.new("TextLabel",quick); quickCount.Size=UDim2.new(1,-12,0,19); quickCount.Position=UDim2.new(0,7,0,30)
quickCount.BackgroundTransparency=1; quickCount.Text="Waypoint: 0"; quickCount.TextColor3=Color3.fromRGB(190,200,215)
quickCount.Font=Enum.Font.GothamBold; quickCount.TextSize=11; quickCount.TextXAlignment=Enum.TextXAlignment.Left; quickCount.ZIndex=21
local quickAdd=button(quick,.04,54,.56,48,"+ WAYPOINT",Color3.fromRGB(40,145,110)); quickAdd.ZIndex=21; quickAdd.TextSize=11
local quickUndo=button(quick,.64,54,.32,48,"UNDO",Color3.fromRGB(90,90,110)); quickUndo.ZIndex=21; quickUndo.TextSize=11
local qDrag,qStart,qPos=false,nil,nil
quickHead.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then qDrag=true; qStart=input.Position; qPos=quick.Position end
end)
UserInputService.InputChanged:Connect(function(input)
    if qDrag and (input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseMovement) then
        local d=input.Position-qStart; quick.Position=UDim2.new(qPos.X.Scale,qPos.X.Offset+d.X,qPos.Y.Scale,qPos.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then qDrag=false end
end)
local status=label(pages[1],.03,3,.94,28,"Waypoint siap digunakan",Color3.fromRGB(175,190,205))
local countLabel=label(pages[1],.03,30,.94,26,"Waypoint: 0")
local bPlay=button(pages[1],.03,62,.30,42,"PLAY",Color3.fromRGB(40,145,110))
local bPause=button(pages[1],.35,62,.30,42,"PAUSE",Color3.fromRGB(190,145,35))
local bStop=button(pages[1],.67,62,.30,42,"STOP",Color3.fromRGB(185,55,60))
local bWp=button(pages[1],.03,116,.94,42,"MENU WAYPOINT  >",Color3.fromRGB(45,125,210))
local bMove=button(pages[1],.03,166,.94,42,"PENGATURAN GERAK  >",Color3.fromRGB(125,65,195))
local bSave=button(pages[1],.03,216,.94,42,"SAVE / LOAD  >",Color3.fromRGB(20,150,155))
local bFlyToggle=button(pages[1],.03,270,.45,38,"FLY: OFF",Color3.fromRGB(175,55,65))
local bNoclip=button(pages[1],.52,270,.45,38,"NOCLIP: OFF",Color3.fromRGB(175,55,65))

-- Drag support for touch and mouse
local drag, dragStart, startPos
frame.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then drag=true; dragStart=input.Position; startPos=frame.Position end
end)
UserInputService.InputChanged:Connect(function(input)
    if drag and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local d=input.Position-dragStart; frame.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then drag=false end end)

-- Proven waypoint pattern: marker reference lives inside its waypoint record.
local function makeMarker(pos,number)
    local part=Instance.new("Part"); part.Name="ZeykunWaypointMarker"; part.Size=Vector3.new(1.5,1.5,1.5); part.Shape=Enum.PartType.Ball; part.Anchored=true; part.CanCollide=false; part.Material=Enum.Material.Neon; part.Color=Color3.fromRGB(80,160,255); part.Position=pos; part.Transparency=HideMarkers and 1 or 0; part.Parent=workspace
    local bb=Instance.new("BillboardGui",part); bb.Size=UDim2.new(0,90,0,28); bb.StudsOffset=Vector3.new(0,2,0); bb.AlwaysOnTop=true; bb.MaxDistance=250; bb.Enabled=not HideMarkers
    local txt=Instance.new("TextLabel",bb); txt.Size=UDim2.new(1,0,1,0); txt.BackgroundTransparency=1; txt.Text=tostring(number); txt.TextColor3=Color3.new(1,1,1); txt.TextStrokeTransparency=0; txt.Font=Enum.Font.GothamBold; txt.TextSize=14
    return part
end
local function refreshMarkers()
    for i,wp in ipairs(WPs) do
        if not wp.Part or not wp.Part.Parent then wp.Part=makeMarker(wp.Pos,i) end
        wp.Part.Position=wp.Pos; wp.Part.Transparency=HideMarkers and 1 or 0
        local bb=wp.Part:FindFirstChildOfClass("BillboardGui"); if bb then bb.Enabled=not HideMarkers; local t=bb:FindFirstChildOfClass("TextLabel"); if t then t.Text=tostring(i) end end
    end
end
local function refreshCount()
    countLabel.Text="Waypoint: "..#WPs
    quickCount.Text="Waypoint: "..#WPs
    refreshMarkers()
end
local function addWaypoint()
    local _,_,root=characterParts(); if not root then status.Text="Character belum siap"; return end
    nextId+=1; local pos=root.Position
    local record={Id=nextId,Pos=pos,Part=nil}; record.Part=makeMarker(pos,#WPs+1); table.insert(WPs,record); refreshCount(); status.Text="Waypoint "..#WPs.." ditambahkan"
end
quickAdd.MouseButton1Click:Connect(addWaypoint)
local function removeWaypoint(index)
    local wp=WPs[index]; if not wp then return end
    if wp.Part then wp.Part:Destroy(); wp.Part=nil end
    table.remove(WPs,index); selected=math.clamp(selected,1,math.max(1,#WPs)); refreshCount()
end
quickUndo.MouseButton1Click:Connect(function()
    if #WPs==0 then status.Text="Belum ada waypoint untuk di-undo"; return end
    removeWaypoint(#WPs); status.Text="Waypoint terakhir dihapus"
end)
local function clearWaypoints()
    stopRoute()
    for _,wp in ipairs(WPs) do if wp.Part then wp.Part:Destroy(); wp.Part=nil end end
    table.clear(WPs); selected=1; refreshCount()
end

-- Waypoint page
local addName=textbox(pages[2],.03,4,.62,34,"Nama waypoint (opsional)")
local addBtn=button(pages[2],.68,4,.29,34,"+ TAMBAH",Color3.fromRGB(40,145,110))
local hideBtn=button(pages[2],.03,46,.45,32,"MARKER: ON",Color3.fromRGB(75,85,105))
local clearBtn=button(pages[2],.52,46,.45,32,"HAPUS SEMUA",Color3.fromRGB(185,55,60))
local wpScroll=Instance.new("ScrollingFrame",pages[2]); wpScroll.Size=UDim2.new(.94,0,0,205); wpScroll.Position=UDim2.new(.03,0,0,86); wpScroll.BackgroundColor3=Color3.fromRGB(27,30,38); wpScroll.BorderSizePixel=0; wpScroll.ScrollBarThickness=5; wpScroll.CanvasSize=UDim2.new(0,0,0,0); wpScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
Instance.new("UICorner",wpScroll).CornerRadius=UDim.new(0,6)
local wpLayout=Instance.new("UIListLayout",wpScroll); wpLayout.Padding=UDim.new(0,5); wpLayout.SortOrder=Enum.SortOrder.LayoutOrder
local function refreshList()
    for _,child in ipairs(wpScroll:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
    for i,wp in ipairs(WPs) do
        local row=Instance.new("Frame",wpScroll); row.Name="WP_"..tostring(wp.Id); row.LayoutOrder=i; row.Size=UDim2.new(1,-8,0,38); row.BackgroundColor3=Color3.fromRGB(38,43,54); row.BorderSizePixel=0; Instance.new("UICorner",row).CornerRadius=UDim.new(0,6)
        local l=label(row,.03,0,.40,38,(i..". ")..(wp.Name or ("Waypoint "..i))); l.TextSize=11
        local tp=button(row,.47,6,.15,26,"TP",Color3.fromRGB(45,145,90)); local fly=button(row,.64,6,.15,26,"FLY",Color3.fromRGB(45,125,210)); local del=button(row,.81,6,.15,26,"X",Color3.fromRGB(185,55,60))
        local id=wp.Id
        tp.MouseButton1Click:Connect(function() stopRoute(); local _,_,root=characterParts(); if root then for _,v in ipairs(WPs) do if v.Id==id then root.CFrame=CFrame.new(v.Pos+Vector3.new(0,3,0)); break end end end end)
        fly.MouseButton1Click:Connect(function() stopRoute(); for _,v in ipairs(WPs) do if v.Id==id then task.spawn(function() local _,_,root=characterParts(); if root then local delta=v.Pos-root.Position; local dist=delta.Magnitude; local duration=math.max(.1,dist/math.max(FlySpeed,10)); local start=root.Position; local t0=os.clock(); while os.clock()-t0<duration and root.Parent do local a=math.clamp((os.clock()-t0)/duration,0,1); local p=start:Lerp(v.Pos+Vector3.new(0,2,0),a); root.CFrame=CFrame.lookAt(p,v.Pos+Vector3.new(0,2,0)); RunService.Heartbeat:Wait() end end end); break end end end)
        del.MouseButton1Click:Connect(function() for idx,v in ipairs(WPs) do if v.Id==id then removeWaypoint(idx); refreshList(); break end end end)
    end
    wpScroll.CanvasSize=UDim2.new(0,0,0,wpLayout.AbsoluteContentSize.Y+8)
end
addBtn.MouseButton1Click:Connect(function() addWaypoint(); local wp=WPs[#WPs]; if wp and addName.Text:match("%S") then wp.Name=addName.Text:sub(1,28) end; addName.Text=""; refreshList() end)
hideBtn.MouseButton1Click:Connect(function() HideMarkers=not HideMarkers; hideBtn.Text=HideMarkers and "MARKER: OFF" or "MARKER: ON"; refreshMarkers() end)
clearBtn.MouseButton1Click:Connect(function() clearWaypoints(); refreshList(); status.Text="Semua waypoint dan marker dihapus" end)

-- Movement settings
local modeBtn=button(pages[3],.03,5,.94,38,"MODE: TELEPORT",Color3.fromRGB(45,125,210))
local speedLabel=label(pages[3],.03,52,.55,30,"Fly Speed: 60")
local speedMinus=button(pages[3],.62,50,.15,32,"-",Color3.fromRGB(58,66,84)); local speedPlus=button(pages[3],.80,50,.17,32,"+",Color3.fromRGB(58,66,84))
local delayLabel=label(pages[3],.03,94,.55,30,"Jeda Loop: 1.0s")
local delayMinus=button(pages[3],.62,92,.15,32,"-",Color3.fromRGB(58,66,84)); local delayPlus=button(pages[3],.80,92,.17,32,"+",Color3.fromRGB(58,66,84))
local loopBtn=button(pages[3],.03,140,.45,38,"LOOP: OFF",Color3.fromRGB(58,66,84))
local flyInfo=label(pages[3],.03,190,.94,55,"Fly/Noclip dapat diaktifkan dari halaman utama. Mode FLY untuk perjalanan waypoint memakai gerak langsung.",Color3.fromRGB(175,185,200)); flyInfo.TextWrapped=true
modeBtn.MouseButton1Click:Connect(function() Mode=(Mode=="TP") and "FLY" or "TP"; modeBtn.Text="MODE: "..(Mode=="TP" and "TELEPORT" or "FLY") end)
speedMinus.MouseButton1Click:Connect(function() FlySpeed=math.max(10,FlySpeed-10); speedLabel.Text="Fly Speed: "..FlySpeed end)
speedPlus.MouseButton1Click:Connect(function() FlySpeed=math.min(250,FlySpeed+10); speedLabel.Text="Fly Speed: "..FlySpeed end)
delayMinus.MouseButton1Click:Connect(function() LoopDelay=math.max(0,math.floor((LoopDelay-.2)*10+.5)/10); delayLabel.Text=string.format("Jeda Loop: %.1fs",LoopDelay) end)
delayPlus.MouseButton1Click:Connect(function() LoopDelay=math.min(10,math.floor((LoopDelay+.2)*10+.5)/10); delayLabel.Text=string.format("Jeda Loop: %.1fs",LoopDelay) end)
loopBtn.MouseButton1Click:Connect(function() Loop=not Loop; loopBtn.Text="LOOP: "..(Loop and "ON" or "OFF"); loopBtn.BackgroundColor3=Loop and Color3.fromRGB(40,145,110) or Color3.fromRGB(58,66,84) end)

-- Fly + noclip toggle (standalone)
local function setNoclip(state)
    NoclipEnabled=state
    if noclipConnection then noclipConnection:Disconnect(); noclipConnection=nil end
    local char=player.Character
    if state then
        collisionCache={}
        noclipConnection=RunService.Stepped:Connect(function()
            local current=player.Character
            if current then for _,p in ipairs(current:GetDescendants()) do if p:IsA("BasePart") then if collisionCache[p]==nil then collisionCache[p]=p.CanCollide end; p.CanCollide=false end end end
        end)
    else
        for part,oldValue in pairs(collisionCache) do if part and part.Parent then part.CanCollide=oldValue end end
        collisionCache={}
    end
    bNoclip.Text="NOCLIP: "..(state and "ON" or "OFF"); bNoclip.BackgroundColor3=state and Color3.fromRGB(40,145,110) or Color3.fromRGB(175,55,65)
end
local function setFly(state)
    FlyEnabled=state
    if flyConnection then flyConnection:Disconnect(); flyConnection=nil end
    if bodyVelocity then bodyVelocity:Destroy(); bodyVelocity=nil end
    if bodyGyro then bodyGyro:Destroy(); bodyGyro=nil end
    local char,hum,root=characterParts()
    if state and root and hum then
        savedWalkSpeed=hum.WalkSpeed; hum.PlatformStand=true
        bodyVelocity=Instance.new("BodyVelocity",root); bodyVelocity.MaxForce=Vector3.new(1e9,1e9,1e9); bodyVelocity.Velocity=Vector3.zero
        bodyGyro=Instance.new("BodyGyro",root); bodyGyro.MaxTorque=Vector3.new(1e9,1e9,1e9); bodyGyro.P=1e5
        flyConnection=RunService.RenderStepped:Connect(function()
            if not FlyEnabled or not root.Parent then return end
            local cam=workspace.CurrentCamera; if not cam then return end
            local dir=Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) or touchMove.Forward then dir+=cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) or touchMove.Back then dir-=cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) or touchMove.Left then dir-=cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) or touchMove.Right then dir+=cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) or touchMove.Up then dir+=Vector3.yAxis end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or touchMove.Down then dir-=Vector3.yAxis end
            bodyVelocity.Velocity=(dir.Magnitude>0 and dir.Unit*FlySpeed or Vector3.zero); bodyGyro.CFrame=cam.CFrame
        end)
    elseif hum then hum.PlatformStand=false; hum.WalkSpeed=savedWalkSpeed end
    bFlyToggle.Text="FLY: "..(state and "ON" or "OFF"); bFlyToggle.BackgroundColor3=state and Color3.fromRGB(40,145,110) or Color3.fromRGB(175,55,65)
end
bFlyToggle.MouseButton1Click:Connect(function() setFly(not FlyEnabled) end)
bNoclip.MouseButton1Click:Connect(function() setNoclip(not NoclipEnabled) end)

-- Touch flight pad for Android/Delta; hold a direction to move, release to stop.
local touchPad=Instance.new("Frame",gui); touchPad.Name="MobileFlyPad"; touchPad.Size=UDim2.new(0,166,0,154); touchPad.Position=UDim2.new(1,-180,1,-174); touchPad.BackgroundColor3=Color3.fromRGB(20,22,28); touchPad.BackgroundTransparency=.12; touchPad.Visible=false; touchPad.Active=true
Instance.new("UICorner",touchPad).CornerRadius=UDim.new(0,12)
local function touchButton(key,x,y,caption)
    local b=button(touchPad,x,y,.30,42,caption,Color3.fromRGB(55,75,105)); b.TextSize=15
    b.InputBegan:Connect(function(input) if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then touchMove[key]=true end end)
    b.InputEnded:Connect(function(input) if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then touchMove[key]=false end end)
end
touchButton("Forward",.35,.04,"▲"); touchButton("Back",.35,.68,"▼"); touchButton("Left",.03,.36,"◀"); touchButton("Right",.67,.36,"▶")
touchButton("Up",.67,.04,"UP"); touchButton("Down",.67,.68,"DN")
local oldSetFly=setFly
setFly=function(state) oldSetFly(state); touchPad.Visible=state end

-- Route runner
local function flyTo(pos)
    local _,hum,root=characterParts(); if not root then return end
    local target=pos+Vector3.new(0,2,0)
    while Playing and (root.Position-target).Magnitude>2 do
        if Paused then task.wait(.1) else
            local delta=target-root.Position; local step=math.min(delta.Magnitude,FlySpeed*RunService.Heartbeat:Wait()); if delta.Magnitude>0 then root.CFrame=CFrame.lookAt(root.Position+delta.Unit*step,target) end
        end
    end
end
local function runRoute()
    if #WPs==0 then status.Text="Tambahkan waypoint dulu"; return end
    if Playing then stopRoute(); status.Text="Rute dihentikan"; return end
    Playing=true; Paused=false; status.Text="Rute berjalan: "..Mode
    task.spawn(function()
        local index=1
        while Playing and #WPs>0 do
            if index>#WPs then if Loop then index=1 else break end end
            local target=WPs[index]
            if target then
                if Mode=="TP" then local _,_,root=characterParts(); if root then root.CFrame=CFrame.new(target.Pos+Vector3.new(0,3,0)) end
                else flyTo(target.Pos) end
            end
            local waited=0
            while Playing and waited<LoopDelay do if Paused then task.wait(.1) else task.wait(.1); waited+=.1 end end
            index+=1
        end
        Playing=false; Paused=false; status.Text="Rute selesai"
    end)
end
bPlay.MouseButton1Click:Connect(runRoute)
bPause.MouseButton1Click:Connect(function() if Playing then Paused=not Paused; bPause.Text=Paused and "LANJUT" or "PAUSE"; status.Text=Paused and "Rute dijeda" or "Rute dilanjutkan" end end)
bStop.MouseButton1Click:Connect(function() stopRoute(); bPause.Text="PAUSE"; status.Text="Rute dihentikan" end)

-- Named save/load with an inline selector (no separate preset-list page).
local saveName=textbox(pages[4],.03,5,.94,36,"Nama rute / pilih save")
local chooseSave=button(pages[4],.03,49,.94,32,"PILIH SAVE TERSIMPAN  v",Color3.fromRGB(75,85,105))
local saveBtn=button(pages[4],.03,90,.45,38,"SAVE",Color3.fromRGB(20,150,155))
local loadBtn=button(pages[4],.52,90,.45,38,"LOAD",Color3.fromRGB(190,145,35))
local deleteBtn=button(pages[4],.03,136,.94,32,"HAPUS SAVE TERPILIH",Color3.fromRGB(185,55,60))
local savedPicker=Instance.new("ScrollingFrame",pages[4]); savedPicker.Size=UDim2.new(.94,0,0,104); savedPicker.Position=UDim2.new(.03,0,0,174)
savedPicker.BackgroundColor3=Color3.fromRGB(27,30,38); savedPicker.BorderSizePixel=0; savedPicker.ScrollBarThickness=4
savedPicker.CanvasSize=UDim2.new(0,0,0,0); savedPicker.Visible=false
Instance.new("UICorner",savedPicker).CornerRadius=UDim.new(0,6)
local saveStatus=label(pages[4],.03,280,.94,18,"Save lokal Delta",Color3.fromRGB(175,190,205)); saveStatus.TextSize=10
local function readSlots()
    if type(readfile)~="function" or type(isfile)~="function" then return nil,"Executor tidak mendukung readfile/isfile" end
    if not isfile(SAVE_FILE) then return {} end
    local ok,raw=pcall(readfile,SAVE_FILE); if not ok then return nil,"Gagal membaca file" end
    local ok2,data=pcall(function() return HttpService:JSONDecode(raw) end); if not ok2 or type(data)~="table" then return nil,"File save rusak" end
    return type(data.slots)=="table" and data.slots or {}
end
local function writeSlots(slots)
    if type(writefile)~="function" then return false,"Executor tidak mendukung writefile" end
    local ok,raw=pcall(function() return HttpService:JSONEncode({version=1,slots=slots}) end); if not ok then return false,"Encode gagal" end
    local ok2,err=pcall(writefile,SAVE_FILE,raw); return ok2,ok2 and nil or tostring(err)
end
local function slotName()
    local n=(saveName.Text or ""):match("^%s*(.-)%s*$")
    if n=="" then return nil end
    n=n:gsub("[^%w%s_%-]","_"):sub(1,32)
    return n
end
local function refreshSavedPicker()
    for _,child in ipairs(savedPicker:GetChildren()) do if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end end
    local slots,err=readSlots()
    if not slots then saveStatus.Text=err; return end
    local names={}; for name,data in pairs(slots) do if type(name)=="string" and type(data)=="table" and type(data.waypoints)=="table" then table.insert(names,name) end end
    table.sort(names)
    if #names==0 then
        local empty=Instance.new("TextLabel",savedPicker); empty.Size=UDim2.new(1,-8,0,30); empty.Position=UDim2.new(0,4,0,0)
        empty.BackgroundTransparency=1; empty.Text="Belum ada save tersimpan"; empty.TextColor3=Color3.fromRGB(170,180,195); empty.Font=Enum.Font.Gotham; empty.TextSize=11; empty.ZIndex=5
    else
        for i,name in ipairs(names) do
            local item=Instance.new("TextButton",savedPicker); item.Size=UDim2.new(1,-8,0,30); item.Position=UDim2.new(0,4,0,(i-1)*34)
            item.BackgroundColor3=Color3.fromRGB(42,49,62); item.Text="  "..name; item.TextColor3=Color3.new(1,1,1)
            item.Font=Enum.Font.GothamBold; item.TextSize=11; item.TextXAlignment=Enum.TextXAlignment.Left; item.ZIndex=5
            Instance.new("UICorner",item).CornerRadius=UDim.new(0,5)
            item.MouseButton1Click:Connect(function() saveName.Text=name; savedPicker.Visible=false; chooseSave.Text="PILIH SAVE TERSIMPAN  v"; saveStatus.Text="Dipilih: "..name end)
        end
    end
    savedPicker.CanvasSize=UDim2.new(0,0,0,math.max(34,#names*34))
end
chooseSave.MouseButton1Click:Connect(function()
    savedPicker.Visible=not savedPicker.Visible
    if savedPicker.Visible then refreshSavedPicker(); chooseSave.Text="TUTUP PILIHAN SAVE  ^" else chooseSave.Text="PILIH SAVE TERSIMPAN  v" end
end)
saveBtn.MouseButton1Click:Connect(function()
    local name=slotName(); if not name then saveStatus.Text="Isi nama rute dulu"; return end
    if #WPs==0 then saveStatus.Text="Belum ada waypoint"; return end
    local slots,err=readSlots(); if not slots then saveStatus.Text=err; return end
    local packed={}; for _,wp in ipairs(WPs) do table.insert(packed,{x=wp.Pos.X,y=wp.Pos.Y,z=wp.Pos.Z,name=wp.Name}) end
    slots[name]={savedAt=os.time(),waypoints=packed}
    local ok,e=writeSlots(slots); saveStatus.Text=ok and ("Tersimpan: "..name.." ("..#packed.." WP)") or (e or "Save gagal")
    if ok then refreshSavedPicker() end
end)
loadBtn.MouseButton1Click:Connect(function()
    local name=slotName(); if not name then saveStatus.Text="Pilih atau isi nama save"; return end
    local slots,err=readSlots(); if not slots then saveStatus.Text=err; return end
    local slot=slots[name]; if type(slot)~="table" or type(slot.waypoints)~="table" then saveStatus.Text="Save '"..name.."' tidak ditemukan"; return end
    local restored={}
    for _,v in ipairs(slot.waypoints) do
        if type(v)=="table" and type(v.x)=="number" and type(v.y)=="number" and type(v.z)=="number" then
            nextId+=1; table.insert(restored,{Id=nextId,Pos=Vector3.new(v.x,v.y,v.z),Name=type(v.name)=="string" and v.name or nil,Part=nil})
        end
    end
    if #restored==0 then saveStatus.Text="Data save kosong/tidak valid"; return end
    clearWaypoints(); WPs=restored; refreshMarkers(); refreshCount(); refreshList(); savedPicker.Visible=false
    saveStatus.Text="Berhasil Load: "..name.." ("..#WPs.." WP)"; status.Text="Rute "..name.." berhasil dimuat"
end)
deleteBtn.MouseButton1Click:Connect(function()
    local name=slotName(); if not name then saveStatus.Text="Pilih save yang mau dihapus"; return end
    local slots,err=readSlots(); if not slots then saveStatus.Text=err; return end
    if slots[name]==nil then saveStatus.Text="Save tidak ditemukan"; return end
    slots[name]=nil; local ok,e=writeSlots(slots)
    saveStatus.Text=ok and ("Save '"..name.."' dihapus") or (e or "Gagal hapus")
    if ok then saveName.Text=""; refreshSavedPicker() end
end)

-- Navigation and minimize
bWp.MouseButton1Click:Connect(function() refreshList(); openPage(2) end)
bMove.MouseButton1Click:Connect(function() openPage(3) end)
bSave.MouseButton1Click:Connect(function() openPage(4) end)
for _,p in ipairs({pages[2],pages[3],pages[4]}) do local back=button(p,.03,300,.94,30,"< KEMBALI",Color3.fromRGB(58,66,84)); back.MouseButton1Click:Connect(function() openPage(1) end) end
local minimized=false
minBtn.MouseButton1Click:Connect(function() minimized=not minimized; for _,p in ipairs(pages) do p.Visible=false end; frame.Size=minimized and UDim2.new(0,190,0,30) or UDim2.new(0,390,0,360); minBtn.Text=minimized and "+" or "-"; if not minimized then openPage(1) end end)
player.CharacterAdded:Connect(function() task.wait(.5); if FlyEnabled then setFly(false) end; if NoclipEnabled then setNoclip(false) end end)

refreshCount(); refreshList()
print("ZEYKUN WAYPOINT TP + FLY + NOCLIP V1.1 READY")
