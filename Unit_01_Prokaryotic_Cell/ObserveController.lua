-- ObserveController（LocalScript）
-- 位置：StarterPlayer > StarterPlayerScripts > ObserveController
-- 作用：收到服务器的 ObserveStructure 事件后，执行完整的 Observe 流程：
--       锁定移动 → 镜头移到固定视角 → 背景稍微变暗 → 生成 3D 人物 + 文字介绍 → 点 X 关闭 → 一切恢复
-- 所有人物共用这一套流程；每个结构的内容来自 ObserveData（文字）和 ObserveCharacters（人物）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local observeFolder = ReplicatedStorage:WaitForChild("Observe")
local DATA = require(observeFolder:WaitForChild("ObserveData"))
local CHARACTERS = require(observeFolder:WaitForChild("ObserveCharacters"))
local ObserveRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ObserveStructure")

-- ★ 可调参数
local CAMERA_FOV = 55          -- 观察时的视野
local STAGE_DISTANCE = 7       -- 人物站在玩家前方多远
local CAMERA_BACK = 3          -- 镜头在玩家身后多远
local CAMERA_HEIGHT = 4.8      -- 镜头离地高度
local DIM_BRIGHTNESS = -0.15   -- 背景变暗程度（0 = 不变暗）
local DIM_SATURATION = -0.1

-- ===== 移动控制（PlayerModule 自带的开关） =====
local controls
task.spawn(function()
	local ok, module = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
	end)
	if ok then controls = module:GetControls() end
end)

-- ===== 界面（全部用代码生成，不需要手动做 UI） =====
local TEXT_DARK = Color3.fromRGB(70, 75, 100)
local TEXT_TITLE = Color3.fromRGB(90, 100, 150)

local gui = Instance.new("ScreenGui")
gui.Name = "ObserveUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local uiRoot = Instance.new("CanvasGroup") -- 整体淡入淡出
uiRoot.Size = UDim2.fromScale(1, 1)
uiRoot.BackgroundTransparency = 1
uiRoot.GroupTransparency = 1
uiRoot.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "InfoPanel"
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.Position = UDim2.new(1, -28, 0.5, 0)
panel.Size = UDim2.fromOffset(360, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
panel.Parent = uiRoot
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 20)
local panelStroke = Instance.new("UIStroke")
panelStroke.Thickness = 3
panelStroke.Parent = panel
local pad = Instance.new("UIPadding")
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 20), UDim.new(0, 22)
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 22), UDim.new(0, 22)
pad.Parent = panel
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 12)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = panel
local panelScale = Instance.new("UIScale", panel)

local titleLabel = Instance.new("TextLabel")
titleLabel.LayoutOrder = 1
titleLabel.BackgroundTransparency = 1
titleLabel.Size = UDim2.new(1, 0, 0, 0)
titleLabel.AutomaticSize = Enum.AutomaticSize.Y
titleLabel.TextWrapped = true
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Font = Enum.Font.FredokaOne
titleLabel.TextSize = 36
titleLabel.TextColor3 = TEXT_TITLE
titleLabel.Parent = panel

local chip = Instance.new("Frame")
chip.LayoutOrder = 2
chip.Size = UDim2.fromOffset(0, 0)
chip.AutomaticSize = Enum.AutomaticSize.XY
chip.Parent = panel
Instance.new("UICorner", chip).CornerRadius = UDim.new(1, 0)
local chipPad = Instance.new("UIPadding")
chipPad.PaddingLeft, chipPad.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
chipPad.PaddingTop, chipPad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
chipPad.Parent = chip
local chipLabel = Instance.new("TextLabel")
chipLabel.BackgroundTransparency = 1
chipLabel.Size = UDim2.fromOffset(0, 0)
chipLabel.AutomaticSize = Enum.AutomaticSize.XY
chipLabel.Font = Enum.Font.FredokaOne
chipLabel.TextSize = 22
chipLabel.TextColor3 = TEXT_DARK
chipLabel.Parent = chip

local bodyLabel = Instance.new("TextLabel")
bodyLabel.LayoutOrder = 3
bodyLabel.BackgroundTransparency = 1
bodyLabel.Size = UDim2.new(1, 0, 0, 0)
bodyLabel.AutomaticSize = Enum.AutomaticSize.Y
bodyLabel.TextWrapped = true
bodyLabel.TextXAlignment = Enum.TextXAlignment.Left
bodyLabel.TextYAlignment = Enum.TextYAlignment.Top
bodyLabel.Font = Enum.Font.GothamMedium
bodyLabel.TextSize = 22
bodyLabel.LineHeight = 1.1
bodyLabel.TextColor3 = TEXT_DARK
bodyLabel.Parent = panel

local closeButton = Instance.new("TextButton") -- 右上角关闭按钮
closeButton.Name = "CloseButton"
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -20, 0, 16)
closeButton.Size = UDim2.fromOffset(56, 56)
closeButton.BackgroundColor3 = Color3.fromRGB(232, 100, 95)
closeButton.Text = "X"
closeButton.Font = Enum.Font.FredokaOne
closeButton.TextSize = 32
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Parent = uiRoot
Instance.new("UICorner", closeButton).CornerRadius = UDim.new(1, 0)
local closeStroke = Instance.new("UIStroke")
closeStroke.Thickness = 3
closeStroke.Color = Color3.new(1, 1, 1)
closeStroke.Parent = closeButton
local closeScale = Instance.new("UIScale", closeButton)

local function updateUIScale() -- 屏幕大小不同，界面跟着缩放
	local camera = Workspace.CurrentCamera
	local s = math.clamp(camera.ViewportSize.Y / 900, 0.75, 1.25)
	panelScale.Scale = s
	closeScale.Scale = s
end
updateUIScale()

-- ===== 状态 =====
local state = "idle" -- idle / opening / open / closing
local session = 0    -- 每次打开 +1，用来丢弃过期的等待
local saved          -- 打开前的镜头、头像状态
local stageFolder, animConn, diedConn, dimEffect

local function tween(instance, seconds, props, style, direction)
	local t = TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.InOut), props)
	t:Play()
	return t
end

-- 隐藏 / 恢复玩家自己的头像（只在本地，别人看不到变化）
local function hideAvatar(character)
	local store = {}
	for _, d in ipairs(character:GetDescendants()) do
		if (d:IsA("BasePart") or d:IsA("Decal")) and d.Transparency < 1 then
			store[d] = d.Transparency
			d.Transparency = 1
		end
	end
	return store
end
local function showAvatar(store)
	if not store then return end
	for d, t in pairs(store) do
		if d.Parent then d.Transparency = t end
	end
end

local function getFloor()
	local cells = Workspace:FindFirstChild("CellSpaces")
	local prok = cells and cells:FindFirstChild("Prokaryotic")
	local room = prok and prok:FindFirstChild("Room")
	return room and room:FindFirstChild("Floor")
end

-- 根据玩家当前位置算出：人物站位 stageCF 和镜头目标 camCF
local function computeView(rootPart, humanoid)
	local camera = Workspace.CurrentCamera
	local floorPart = getFloor()
	local floorY = rootPart.Position.Y - humanoid.HipHeight - rootPart.Size.Y / 2
	local feet = Vector3.new(rootPart.Position.X, floorY, rootPart.Position.Z)

	-- 前方：优先朝房间中心（人物站在细胞这一侧，背景是细胞），太靠近中心就用镜头朝向
	local forward
	if floorPart then
		local toCenter = Vector3.new(floorPart.Position.X - feet.X, 0, floorPart.Position.Z - feet.Z)
		if toCenter.Magnitude > 4 then forward = toCenter.Unit end
	end
	if not forward then
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		forward = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
	end

	local function clampToRoom(v, margin) -- 不要把人物或镜头放到墙外
		if not floorPart then return v end
		local hx, hz = floorPart.Size.X / 2 - margin, floorPart.Size.Z / 2 - margin
		return Vector3.new(
			math.clamp(v.X, floorPart.Position.X - hx, floorPart.Position.X + hx), v.Y,
			math.clamp(v.Z, floorPart.Position.Z - hz, floorPart.Position.Z + hz))
	end

	local stagePos = clampToRoom(feet + forward * STAGE_DISTANCE, 3) + Vector3.new(0, 0.5, 0)
	local camPos = clampToRoom(feet - forward * CAMERA_BACK, 1.5) + Vector3.new(0, CAMERA_HEIGHT, 0)

	local toCam = Vector3.new(camPos.X - stagePos.X, 0, camPos.Z - stagePos.Z)
	if toCam.Magnitude < 1 then toCam = -forward end
	local stageCF = CFrame.lookAt(stagePos, stagePos + toCam) -- 人物正面朝向镜头

	-- 镜头瞄准点放在人物局部 -X 一侧（画面右侧），人物就会出现在画面偏左，文字面板在右边
	local target = stageCF:PointToWorldSpace(Vector3.new(-2.4, 3.0, 0))
	return stageCF, CFrame.lookAt(camPos, target)
end

-- 生成舞台：圆形底座 + 补光 + 人物模型
local function buildStage(stageCF, builder, cfg)
	local folder = Instance.new("Folder")
	folder.Name = "ObserveStage"
	folder.Parent = Workspace

	local base = Instance.new("Part")
	base.Name = "StagePad"
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.CastShadow = true, false, false, false, false
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(0.2, 7, 7)
	base.CFrame = stageCF * CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
	base.Color = Color3.fromRGB(250, 246, 238)
	base.Material = Enum.Material.SmoothPlastic
	base.Parent = folder

	local lamp = Instance.new("Part")
	lamp.Name = "StageLight"
	lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch = true, false, false, false
	lamp.Transparency = 1
	lamp.Size = Vector3.new(1, 1, 1)
	lamp.CFrame = stageCF * CFrame.new(0, 7, -5)
	lamp.Parent = folder
	local pl = Instance.new("PointLight")
	pl.Brightness = 1.2
	pl.Range = 26
	pl.Color = Color3.fromRGB(255, 244, 225)
	pl.Shadows = false
	pl.Parent = lamp

	local model = Instance.new("Model")
	model.Name = "Character"
	model.Parent = folder
	local ok, animate = pcall(builder, model, stageCF, cfg.color)
	if not ok then
		warn("Observe: 人物生成失败 - " .. tostring(animate))
		animate = nil
	end
	model.WorldPivot = stageCF
	return folder, model, animate
end

-- 恢复一切（幂等，可以重复调用）
local function cleanup()
	if animConn then animConn:Disconnect() animConn = nil end
	if diedConn then diedConn:Disconnect() diedConn = nil end
	if stageFolder then stageFolder:Destroy() stageFolder = nil end
	if dimEffect then dimEffect:Destroy() dimEffect = nil end
	gui.Enabled = false
	uiRoot.GroupTransparency = 1

	if saved then
		showAvatar(saved.avatar)
		local camera = Workspace.CurrentCamera
		camera.FieldOfView = saved.fov
		camera.CameraType = saved.cameraType
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then camera.CameraSubject = humanoid end
	end
	saved = nil

	if controls then controls:Enable() end
	ProximityPromptService.Enabled = true
	state = "idle"
end

-- ===== 打开 =====
local function openObserve(key)
	local cfg, builder = DATA[key], CHARACTERS[key]
	if state ~= "idle" or not cfg or type(builder) ~= "function" then return end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart or humanoid.Health <= 0 then return end

	state = "opening"
	session = session + 1
	local mySession = session
	local camera = Workspace.CurrentCamera

	saved = { cameraType = camera.CameraType, cframe = camera.CFrame, fov = camera.FieldOfView }
	if controls then controls:Disable() end      -- 1. 锁定移动
	ProximityPromptService.Enabled = false       --    观察期间不会误触别的交互点
	diedConn = humanoid.Died:Connect(function()
		if state ~= "idle" then session = session + 1 cleanup() end
	end)

	-- 2. 镜头平滑移到固定视角；3. 背景稍微变暗
	local stageCF, camCF = computeView(rootPart, humanoid)
	updateUIScale()
	dimEffect = Instance.new("ColorCorrectionEffect")
	dimEffect.Name = "ObserveDim"
	dimEffect.Parent = Lighting
	tween(dimEffect, 0.6, { Brightness = DIM_BRIGHTNESS, Saturation = DIM_SATURATION })
	camera.CameraType = Enum.CameraType.Scriptable
	local camTween = tween(camera, 0.9, { CFrame = camCF, FieldOfView = CAMERA_FOV })
	camTween.Completed:Wait()
	if session ~= mySession then return end

	-- 4. 头像隐藏 + 人物登场（从小弹到正常大小，并轻轻上下晃动）
	saved.avatar = hideAvatar(character)
	local model, animate
	stageFolder, model, animate = buildStage(stageCF, builder, cfg)
	local scaleValue = Instance.new("NumberValue")
	scaleValue.Value = 0.35
	pcall(function() model:ScaleTo(0.35) end)
	scaleValue.Changed:Connect(function(v) pcall(function() model:ScaleTo(v) end) end)
	local popIn = tween(scaleValue, 0.5, { Value = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local animReady = false -- 弹出动画结束后才开始播放人物自己的动作
	popIn.Completed:Connect(function()
		scaleValue:Destroy()
		animReady = true
	end)

	local t0 = os.clock()
	animConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		model:PivotTo(stageCF * CFrame.new(0, math.sin(t * 2.2) * 0.12, 0) * CFrame.Angles(0, math.sin(t * 0.9) * 0.1, 0))
		if animate and animReady then
			local ok, err = pcall(animate, t, model:GetPivot())
			if not ok then
				warn("Observe: 人物动作出错 - " .. tostring(err))
				animate = nil
			end
		end
	end)

	-- 5. 文字介绍 + 6. 右上角关闭按钮
	titleLabel.Text = cfg.name
	chipLabel.Text = cfg.keyword
	bodyLabel.Text = cfg.text
	panelStroke.Color = cfg.color
	chip.BackgroundColor3 = cfg.color
	gui.Enabled = true
	tween(uiRoot, 0.3, { GroupTransparency = 0 })
	state = "open"
end

-- ===== 关闭（7. 镜头回到原位，恢复移动） =====
local function closeObserve()
	if state ~= "open" then return end
	state = "closing"
	local mySession = session
	local camera = Workspace.CurrentCamera
	local original = saved

	local fade = tween(uiRoot, 0.2, { GroupTransparency = 1 })
	fade.Completed:Wait()
	if session ~= mySession then return end
	if stageFolder then stageFolder:Destroy() stageFolder = nil end
	if animConn then animConn:Disconnect() animConn = nil end
	showAvatar(original.avatar)
	original.avatar = nil
	if dimEffect then tween(dimEffect, 0.6, { Brightness = 0, Saturation = 0 }) end
	local back = tween(camera, 0.7, { CFrame = original.cframe or camera.CFrame, FieldOfView = original.fov })
	back.Completed:Wait()
	if session ~= mySession then return end
	cleanup()
end

closeButton.Activated:Connect(closeObserve)
ObserveRemote.OnClientEvent:Connect(openObserve)

-- 角色被移除（重置、死亡等）时，直接恢复，不留下锁死的状态
player.CharacterRemoving:Connect(function()
	if state ~= "idle" then
		session = session + 1
		cleanup()
	end
end)