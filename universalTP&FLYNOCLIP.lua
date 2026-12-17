-- QA Anti-Cheat Tester (Speed 1000, Auto wp1/wp2, Clear All, & TP/Fly per Baris)
-- Tempatkan sebagai LocalScript di StarterPlayer -> StarterPlayerScripts atau StarterGui

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)

local existing = playerGui:FindFirstChild("QATesterMainGUI")
if existing then existing:Destroy() end

-- State Sistem
local flyNoclipActive = false
local flySpeed = 60
local loopDelay = 1.5
local isAutoFlying = false
local isLooping = false
local loopMode = "TP" -- "TP" atau "FLY"
local wpCounter = 0 -- Penghitung urutan wp1, wp2, wp3...
local waypoints = {}
local waypointMarkers = {}

local function getCharacterParts()
	local char = player.Character
	if not char then return nil, nil, nil end
	return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end

-- ==========================================
-- 1. BUAT GUI
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "QATesterMainGUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999
screenGui.Parent = playerGui

local reopenBtn = Instance.new("TextButton")
reopenBtn.Name = "ReopenBtn"
reopenBtn.Size = UDim2.new(0, 90, 0, 32)
reopenBtn.Position = UDim2.new(0, 15, 0, 70)
reopenBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
reopenBtn.Text = "Buka QA"
reopenBtn.TextColor3 = Color3.fromRGB(100, 220, 255)
reopenBtn.Font = Enum.Font.GothamBold
reopenBtn.TextSize = 12
reopenBtn.Visible = false
reopenBtn.Parent = screenGui
Instance.new("UICorner", reopenBtn).CornerRadius = UDim.new(0, 8)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 295, 0, 475)
mainFrame.Position = UDim2.new(0, 20, 0, 75)
mainFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = screenGui

Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(60, 65, 80)
stroke.Thickness = 1.5
stroke.Parent = mainFrame

-- Header
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 36)
header.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
header.BorderSizePixel = 0
header.Parent = mainFrame
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -75, 1, 0)
titleLabel.Position = UDim2.new(0, 12, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "QA Tester: Fly & Waypoint"
titleLabel.TextColor3 = Color3.fromRGB(240, 245, 255)
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = header

-- Drag System
local dragging, dragInput, dragStart, startPos
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)
header.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 26, 0, 24)
minBtn.Position = UDim2.new(1, -62, 0.5, -12)
minBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 70)
minBtn.Text = "-"
minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 15
minBtn.Parent = header
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 26, 0, 24)
closeBtn.Position = UDim2.new(1, -32, 0.5, -12)
closeBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 65)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 13
closeBtn.Parent = header
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

local contentFrame = Instance.new("Frame")
contentFrame.Size = UDim2.new(1, -20, 1, -44)
contentFrame.Position = UDim2.new(0, 10, 0, 40)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = mainFrame

local isMinimized = false
minBtn.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized
	contentFrame.Visible = not isMinimized
	mainFrame.Size = isMinimized and UDim2.new(0, 295, 0, 36) or UDim2.new(0, 295, 0, 475)
	minBtn.Text = isMinimized and "+" or "-"
end)

-- ==========================================
-- 2. KONTROL FLY + NOCLIP & KECEPATAN (MAX 1000)
-- ==========================================
local flyToggleBtn = Instance.new("TextButton")
flyToggleBtn.Size = UDim2.new(1, 0, 0, 34)
flyToggleBtn.Position = UDim2.new(0, 0, 0, 2)
flyToggleBtn.BackgroundColor3 = Color3.fromRGB(180, 55, 65)
flyToggleBtn.Text = "Fly + Noclip : OFF"
flyToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
flyToggleBtn.Font = Enum.Font.GothamBold
flyToggleBtn.TextSize = 13
flyToggleBtn.Parent = contentFrame
Instance.new("UICorner", flyToggleBtn).CornerRadius = UDim.new(0, 8)

local speedFrame = Instance.new("Frame")
speedFrame.Size = UDim2.new(1, 0, 0, 30)
speedFrame.Position = UDim2.new(0, 0, 0, 42)
speedFrame.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
speedFrame.Parent = contentFrame
Instance.new("UICorner", speedFrame).CornerRadius = UDim.new(0, 8)

local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.new(0.60, 0, 1, 0)
speedLabel.Position = UDim2.new(0, 10, 0, 0)
speedLabel.BackgroundTransparency = 1
speedLabel.Text = "Fly Speed (16-1000):"
speedLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
speedLabel.Font = Enum.Font.Gotham
speedLabel.TextSize = 12
speedLabel.TextXAlignment = Enum.TextXAlignment.Left
speedLabel.Parent = speedFrame

local speedBox = Instance.new("TextBox")
speedBox.Size = UDim2.new(0.32, 0, 0, 22)
speedBox.Position = UDim2.new(0.64, 0, 0.5, -11)
speedBox.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
speedBox.Text = tostring(flySpeed)
speedBox.TextColor3 = Color3.fromRGB(100, 220, 255)
speedBox.Font = Enum.Font.GothamBold
speedBox.TextSize = 12
speedBox.ClearTextOnFocus = false
speedBox.Parent = speedFrame
Instance.new("UICorner", speedBox).CornerRadius = UDim.new(0, 6)

speedBox.FocusLost:Connect(function()
	local val = tonumber(speedBox.Text)
	if val then flySpeed = math.clamp(val, 16, 1000) end
	speedBox.Text = tostring(flySpeed)
end)

-- ==========================================
-- 3. KONTROL WAYPOINT, CLEAR ALL, DELAY, & LOOP
-- ==========================================
local wpNameInput = Instance.new("TextBox")
wpNameInput.Size = UDim2.new(0.62, 0, 0, 30)
wpNameInput.Position = UDim2.new(0, 0, 0, 80)
wpNameInput.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
wpNameInput.PlaceholderText = "Nama (kosong = wp1..)"
wpNameInput.Text = ""
wpNameInput.TextColor3 = Color3.fromRGB(255, 255, 255)
wpNameInput.Font = Enum.Font.Gotham
wpNameInput.TextSize = 12
wpNameInput.Parent = contentFrame
Instance.new("UICorner", wpNameInput).CornerRadius = UDim.new(0, 6)

local addWpBtn = Instance.new("TextButton")
addWpBtn.Size = UDim2.new(0.35, 0, 0, 30)
addWpBtn.Position = UDim2.new(0.65, 0, 0, 80)
addWpBtn.BackgroundColor3 = Color3.fromRGB(45, 135, 220)
addWpBtn.Text = "+ Pasang"
addWpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
addWpBtn.Font = Enum.Font.GothamBold
addWpBtn.TextSize = 12
addWpBtn.Parent = contentFrame
Instance.new("UICorner", addWpBtn).CornerRadius = UDim.new(0, 6)

local loopFrame = Instance.new("Frame")
loopFrame.Size = UDim2.new(1, 0, 0, 68)
loopFrame.Position = UDim2.new(0, 0, 0, 116)
loopFrame.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
loopFrame.Parent = contentFrame
Instance.new("UICorner", loopFrame).CornerRadius = UDim.new(0, 8)

local delayLabel = Instance.new("TextLabel")
delayLabel.Size = UDim2.new(0.45, 0, 0, 28)
delayLabel.Position = UDim2.new(0, 8, 0, 3)
delayLabel.BackgroundTransparency = 1
delayLabel.Text = "Delay (detik):"
delayLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
delayLabel.Font = Enum.Font.Gotham
delayLabel.TextSize = 12
delayLabel.TextXAlignment = Enum.TextXAlignment.Left
delayLabel.Parent = loopFrame

local delayBox = Instance.new("TextBox")
delayBox.Size = UDim2.new(0.22, 0, 0, 22)
delayBox.Position = UDim2.new(0.42, 0, 0, 6)
delayBox.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
delayBox.Text = tostring(loopDelay)
delayBox.TextColor3 = Color3.fromRGB(255, 210, 90)
delayBox.Font = Enum.Font.GothamBold
delayBox.TextSize = 12
delayBox.ClearTextOnFocus = false
delayBox.Parent = loopFrame
Instance.new("UICorner", delayBox).CornerRadius = UDim.new(0, 5)

delayBox.FocusLost:Connect(function()
	local val = tonumber(delayBox.Text)
	if val then loopDelay = math.clamp(val, 0.1, 60) end
	delayBox.Text = tostring(loopDelay)
end)

local modeSwitchBtn = Instance.new("TextButton")
modeSwitchBtn.Size = UDim2.new(0.3, 0, 0, 22)
modeSwitchBtn.Position = UDim2.new(0.67, 0, 0, 6)
modeSwitchBtn.BackgroundColor3 = Color3.fromRGB(60, 150, 90)
modeSwitchBtn.Text = "Mode: TP"
modeSwitchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
modeSwitchBtn.Font = Enum.Font.GothamBold
modeSwitchBtn.TextSize = 11
modeSwitchBtn.Parent = loopFrame
Instance.new("UICorner", modeSwitchBtn).CornerRadius = UDim.new(0, 5)

modeSwitchBtn.MouseButton1Click:Connect(function()
	if loopMode == "TP" then
		loopMode = "FLY"
		modeSwitchBtn.Text = "Mode: FLY"
		modeSwitchBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 210)
	else
		loopMode = "TP"
		modeSwitchBtn.Text = "Mode: TP"
		modeSwitchBtn.BackgroundColor3 = Color3.fromRGB(60, 150, 90)
	end
end)

local startLoopBtn = Instance.new("TextButton")
startLoopBtn.Size = UDim2.new(1, -16, 0, 28)
startLoopBtn.Position = UDim2.new(0, 8, 0, 34)
startLoopBtn.BackgroundColor3 = Color3.fromRGB(70, 80, 105)
startLoopBtn.Text = "Mulai Auto Loop Waypoint"
startLoopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
startLoopBtn.Font = Enum.Font.GothamBold
startLoopBtn.TextSize = 12
startLoopBtn.Parent = loopFrame
Instance.new("UICorner", startLoopBtn).CornerRadius = UDim.new(0, 6)

-- Header Daftar Waypoint + Tombol Hapus Semua
local listHeaderBar = Instance.new("Frame")
listHeaderBar.Size = UDim2.new(1, 0, 0, 24)
listHeaderBar.Position = UDim2.new(0, 0, 0, 190)
listHeaderBar.BackgroundTransparency = 1
listHeaderBar.Parent = contentFrame

local listTitle = Instance.new("TextLabel")
listTitle.Size = UDim2.new(0.55, 0, 1, 0)
listTitle.BackgroundTransparency = 1
listTitle.Text = "Daftar Waypoint (0)"
listTitle.TextColor3 = Color3.fromRGB(200, 205, 220)
listTitle.Font = Enum.Font.GothamBold
listTitle.TextSize = 12
listTitle.TextXAlignment = Enum.TextXAlignment.Left
listTitle.Parent = listHeaderBar

local clearAllBtn = Instance.new("TextButton")
clearAllBtn.Size = UDim2.new(0.40, 0, 0, 22)
clearAllBtn.Position = UDim2.new(0.60, 0, 0.5, -11)
clearAllBtn.BackgroundColor3 = Color3.fromRGB(165, 50, 58)
clearAllBtn.Text = "Hapus Semua"
clearAllBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
clearAllBtn.Font = Enum.Font.GothamBold
clearAllBtn.TextSize = 11
clearAllBtn.Parent = listHeaderBar
Instance.new("UICorner", clearAllBtn).CornerRadius = UDim.new(0, 5)

-- Daftar Waypoint
local wpScroll = Instance.new("ScrollingFrame")
wpScroll.Size = UDim2.new(1, 0, 0, 205)
wpScroll.Position = UDim2.new(0, 0, 0, 218)
wpScroll.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
wpScroll.BorderSizePixel = 0
wpScroll.ScrollBarThickness = 5
wpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
wpScroll.Parent = contentFrame
Instance.new("UICorner", wpScroll).CornerRadius = UDim.new(0, 8)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = wpScroll

local listPadding = Instance.new("UIPadding")
listPadding.PaddingTop = UDim.new(0, 6)
listPadding.PaddingBottom = UDim.new(0, 6)
listPadding.PaddingLeft = UDim.new(0, 6)
listPadding.PaddingRight = UDim.new(0, 8)
listPadding.Parent = wpScroll

listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	wpScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)

-- ==========================================
-- 4. LOGIKA FLY + NOCLIP & AUTO-FLY PRESISI
-- ==========================================
local bodyGyro, bodyVel

local function setFlyNoclip(state)
	flyNoclipActive = state
	local char, hum, root = getCharacterParts()
	
	if bodyGyro then bodyGyro:Destroy() bodyGyro = nil end
	if bodyVel then bodyVel:Destroy() bodyVel = nil end
	
	if flyNoclipActive then
		flyToggleBtn.Text = "Fly + Noclip : ON"
		flyToggleBtn.BackgroundColor3 = Color3.fromRGB(46, 170, 95)
		
		if root and hum then
			hum.PlatformStand = true
			
			bodyGyro = Instance.new("BodyGyro")
			bodyGyro.P = 9e4
			bodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
			bodyGyro.CFrame = root.CFrame
			bodyGyro.Parent = root
			
			bodyVel = Instance.new("BodyVelocity")
			bodyVel.Velocity = Vector3.zero
			bodyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
			bodyVel.Parent = root
		end
	else
		isAutoFlying = false
		flyToggleBtn.Text = "Fly + Noclip : OFF"
		flyToggleBtn.BackgroundColor3 = Color3.fromRGB(180, 55, 65)
		
		if hum then hum.PlatformStand = false end
		
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.CanCollide = true
				end
			end
		end
	end
end

local function stopLoop()
	isLooping = false
	isAutoFlying = false
	if bodyVel then bodyVel.Velocity = Vector3.zero end
	startLoopBtn.Text = "Mulai Auto Loop Waypoint"
	startLoopBtn.BackgroundColor3 = Color3.fromRGB(70, 80, 105)
end

closeBtn.MouseButton1Click:Connect(function()
	stopLoop()
	if flyNoclipActive then setFlyNoclip(false) end
	mainFrame.Visible = false
	reopenBtn.Visible = true
end)

reopenBtn.MouseButton1Click:Connect(function()
	mainFrame.Visible = true
	reopenBtn.Visible = false
end)

flyToggleBtn.MouseButton1Click:Connect(function()
	if flyNoclipActive and isLooping then stopLoop() end
	isAutoFlying = false
	setFlyNoclip(not flyNoclipActive)
end)

player.CharacterAdded:Connect(function()
	isAutoFlying = false
	if flyNoclipActive then
		task.wait(0.25)
		setFlyNoclip(true)
	end
end)

RunService.Stepped:Connect(function()
	if not flyNoclipActive and not isAutoFlying then return end
	local char = getCharacterParts()
	if char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	if not flyNoclipActive or isAutoFlying then return end
	local _, hum, root = getCharacterParts()
	local cam = workspace.CurrentCamera
	if not root or not hum or not cam or not bodyVel or not bodyGyro then return end
	
	local camCF = cam.CFrame
	local moveDir = Vector3.zero
	
	local humMove = hum.MoveDirection
	if humMove.Magnitude > 0 then
		local camLookFlat = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
		local camRightFlat = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
		if camLookFlat.Magnitude > 0 then camLookFlat = camLookFlat.Unit end
		if camRightFlat.Magnitude > 0 then camRightFlat = camRightFlat.Unit end
		
		local forwardAmount = humMove:Dot(camLookFlat)
		local rightAmount = humMove:Dot(camRightFlat)
		moveDir = (camCF.LookVector * forwardAmount) + (camCF.RightVector * rightAmount)
	end
	
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir -= Vector3.new(0, 1, 0) end
	
	if moveDir.Magnitude > 0 then
		moveDir = moveDir.Unit
	end
	
	bodyVel.Velocity = moveDir * flySpeed
	bodyGyro.CFrame = camCF
end)

local function flyToWaypointAsync(targetCFrame)
	if not flyNoclipActive then
		setFlyNoclip(true)
	end
	isAutoFlying = true
	
	while isAutoFlying and flyNoclipActive do
		local dt = RunService.Heartbeat:Wait()
		local _, _, root = getCharacterParts()
		if not root or not bodyVel or not bodyGyro then break end
		
		local currentPos = root.Position
		local targetPos = targetCFrame.Position
		local diff = targetPos - currentPos
		local dist = diff.Magnitude
		local stepDist = flySpeed * dt
		
		if dist <= math.max(stepDist, 2.5) then
			root.CFrame = targetCFrame
			root.AssemblyLinearVelocity = Vector3.zero
			bodyVel.Velocity = Vector3.zero
			isAutoFlying = false
			break
		end
		
		local direction = diff.Unit
		bodyVel.Velocity = direction * flySpeed
		bodyGyro.CFrame = CFrame.lookAt(currentPos, targetPos)
	end
end

startLoopBtn.MouseButton1Click:Connect(function()
	if isLooping then stopLoop() return end
	if #waypoints == 0 then return end
	
	isLooping = true
	startLoopBtn.Text = "Stop Auto Loop"
	startLoopBtn.BackgroundColor3 = Color3.fromRGB(190, 65, 65)
	
	task.spawn(function()
		local index = 1
		while isLooping do
			if #waypoints == 0 then stopLoop() break end
			if index > #waypoints then index = 1 end
			
			local targetWP = waypoints[index]
			local _, _, root = getCharacterParts()
			if targetWP and root then
				if loopMode == "TP" then
					isAutoFlying = false
					root.CFrame = targetWP.CFrame
				elseif loopMode == "FLY" then
					flyToWaypointAsync(targetWP.CFrame)
				end
			end
			
			local elapsed = 0
			while elapsed < loopDelay and isLooping do
				elapsed += task.wait(0.1)
			end
			index += 1
		end
	end)
end)

-- ==========================================
-- 5. VISUAL MARKER & DAFTAR WAYPOINT
-- ==========================================
local function createMarker(name, cf)
	local part = Instance.new("Part")
	part.Name = "QAWaypointMarker"
	part.Size = Vector3.new(1.5, 1.5, 1.5)
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(0, 210, 255)
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = cf
	part.Parent = workspace
	
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 120, 0, 30)
	billboard.StudsOffset = UDim2.new(0, 0, 2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = part
	
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = name
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextStrokeTransparency = 0.3
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.Parent = billboard
	
	return part
end

local function refreshWaypointList()
	listTitle.Text = "Daftar Waypoint (" .. tostring(#waypoints) .. ")"
	
	for _, child in ipairs(wpScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	
	for i, wp in ipairs(waypoints) do
		local item = Instance.new("Frame")
		item.Name = "WPItem_" .. tostring(i)
		item.LayoutOrder = i
		item.Size = UDim2.new(1, 0, 0, 36)
		item.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
		item.BorderSizePixel = 0
		item.Parent = wpScroll
		Instance.new("UICorner", item).CornerRadius = UDim.new(0, 6)
		
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.42, 0, 1, 0)
		nameLbl.Position = UDim2.new(0, 8, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = wp.Name
		nameLbl.TextColor3 = Color3.fromRGB(240, 240, 245)
		nameLbl.Font = Enum.Font.GothamSemibold
		nameLbl.TextSize = 12
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Parent = item
		

		-- Menu Teleport per Baris (Skip ke WP ini)
		local tpBtn = Instance.new("TextButton")
		tpBtn.Size = UDim2.new(0, 36, 0, 24)
		tpBtn.Position = UDim2.new(0.46, 0, 0.5, -12)
		tpBtn.BackgroundColor3 = Color3.fromRGB(60, 150, 90)
		tpBtn.Text = "TP"
		tpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		tpBtn.Font = Enum.Font.GothamBold
		tpBtn.TextSize = 11
		tpBtn.Parent = item
		Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0, 5)
		
		tpBtn.MouseButton1Click:Connect(function()
			stopLoop()
			local _, _, root = getCharacterParts()
			if root then root.CFrame = wp.CFrame end
		end)
		
		-- Menu Fly per Baris
		local flyBtn = Instance.new("TextButton")
		flyBtn.Size = UDim2.new(0, 36, 0, 24)
		flyBtn.Position = UDim2.new(0.64, 0, 0.5, -12)
		flyBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 210)
		flyBtn.Text = "Fly"
		flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		flyBtn.Font = Enum.Font.GothamBold
		flyBtn.TextSize = 11
		flyBtn.Parent = item
		Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 5)
		
		flyBtn.MouseButton1Click:Connect(function()
			stopLoop()
			task.spawn(function() flyToWaypointAsync(wp.CFrame) end)
		end)
		
		-- Tombol Hapus WP Satuan
		local delBtn = Instance.new("TextButton")
		delBtn.Size = UDim2.new(0, 26, 0, 24)
		delBtn.Position = UDim2.new(0.84, 0, 0.5, -12)
		delBtn.BackgroundColor3 = Color3.fromRGB(185, 60, 65)
		delBtn.Text = "X"
		delBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		delBtn.Font = Enum.Font.GothamBold
		delBtn.TextSize = 11
		delBtn.Parent = item
		Instance.new("UICorner", delBtn).CornerRadius = UDim.new(0, 5)
		
		delBtn.MouseButton1Click:Connect(function()
			if waypointMarkers[i] then
				waypointMarkers[i]:Destroy()
				table.remove(waypointMarkers, i)
			end
			table.remove(waypoints, i)
			refreshWaypointList()
		end)
	end
end

-- Tombol Hapus Semua Waypoint
clearAllBtn.MouseButton1Click:Connect(function()
	stopLoop()
	for _, marker in ipairs(waypointMarkers) do
		if marker then marker:Destroy() end
	end
	table.clear(waypointMarkers)
	table.clear(waypoints)
	wpCounter = 0
	refreshWaypointList()
end)

-- Tambah Waypoint Baru (Otomatis wp1, wp2, wp3... jika nama kosong)
addWpBtn.MouseButton1Click:Connect(function()
	local _, _, root = getCharacterParts()
	if not root then return end
	
	wpCounter += 1
	local customName = wpNameInput.Text
	if customName == "" or customName:match("^%s*$") then
		customName = "wp" .. tostring(wpCounter)
	end
	
	local savedCF = root.CFrame
	table.insert(waypoints, {Name = customName, CFrame = savedCF})
	table.insert(waypointMarkers, createMarker(customName, savedCF))
	
	wpNameInput.Text = ""
	refreshWaypointList()
end)
