-- MicroscopeService（Script）
-- 位置：ServerScriptService（必须是真正的 Script，不是命令栏）
-- 作用：处理所有互动提示：显微镜、细胞结构 Observe、细胞空间出口
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LAB_RETURN = CFrame.new(-14, 5, 0) -- 从细胞空间回到实验室的位置（原核桌前）
local MAX_DISTANCE = 20 -- 选择切片时，玩家离显微镜的最大距离
local COOLDOWN = 0.5

-- 哪些结构已经做好 3D 人物（键 = BuildCells 里交互区的名字，也是 ObserveData / ObserveCharacters 的键）
-- 没列在这里的结构仍然用旧的文字提示。想先只测试一个人物，就只留 Capsule = true。
local OBSERVE_READY = {
	Capsule = true,
	CellWall = true,
	PlasmaMembrane = true,
	Nucleoid = true,
	Ribosome = true,
	Mesosome = true,
	Cytoplasm = true,
	Flagellum = true,
}

-- ===== RemoteEvent =====
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local function getRemote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local ShowMessage = getRemote("ShowMessage")             -- 服务器 → 客户端：显示提示
local OpenCellSelect = getRemote("OpenCellSelect")       -- 服务器 → 客户端：打开切片选择界面
local SelectCell = getRemote("SelectCell")               -- 客户端 → 服务器：玩家选了哪个切片
local ObserveStructure = getRemote("ObserveStructure")   -- 服务器 → 客户端：打开某个结构的 3D 人物展示

-- ===== 找东西 =====
local lab = Workspace:WaitForChild("Laboratory")
local interactables = lab:WaitForChild("Interactables")
local cells = Workspace:FindFirstChild("CellSpaces")

local function teleport(player, cf)
	local character = player.Character
	if character then character:PivotTo(cf) end
end

-- 防连点（只用在客户端能直接调用的 SelectCell 上）
local lastAction = {}
local function onCooldown(player)
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < COOLDOWN then return true end
	lastAction[player] = now
	return false
end
Players.PlayerRemoving:Connect(function(player) lastAction[player] = nil end)

-- ===== 显微镜 =====
interactables:WaitForChild("Microscope_Prokaryotic").PromptAnchor.ObservePrompt.Triggered:Connect(function(player)
	local entry = cells and cells:FindFirstChild("Prokaryotic") and cells.Prokaryotic:FindFirstChild("EntryPoint")
	if entry then
		teleport(player, entry.CFrame + Vector3.new(0, 3, 0))
	else
		ShowMessage:FireClient(player, "Prokaryotic Cell - Cell exploration coming soon")
	end
end)

local eukMicroscope = interactables:WaitForChild("Microscope_Eukaryotic")
eukMicroscope.PromptAnchor.ObservePrompt.Triggered:Connect(function(player)
	OpenCellSelect:FireClient(player)
end)

SelectCell.OnServerEvent:Connect(function(player, cellType)
	-- 不信任客户端：检查内容、冷却、距离
	if cellType ~= "Animal" and cellType ~= "Plant" then return end
	if onCooldown(player) then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	if (root.Position - eukMicroscope:GetPivot().Position).Magnitude > MAX_DISTANCE then return end

	ShowMessage:FireClient(player, cellType .. " Cell - Cell exploration coming soon")
end)

-- ===== 细胞空间里的提示（Info / Exit，由 BuildCells 创建） =====
if cells then
	for _, d in ipairs(cells:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			if d.Name == "ExitPrompt" then
				d.Triggered:Connect(function(player) teleport(player, LAB_RETURN) end)
			elseif d:GetAttribute("Fact") then
				-- 交互点锚点叫 Zone_Capsule、Zone_CellWall……去掉前缀就是结构的键
				local key = (d.Parent.Name:gsub("^Zone_", ""))
				d.Triggered:Connect(function(player)
					if OBSERVE_READY[key] then
						ObserveStructure:FireClient(player, key)
					else
						ShowMessage:FireClient(player, d:GetAttribute("Fact"))
					end
				end)
			end
		end
	end
end