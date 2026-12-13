-- ObserveCharacters（ModuleScript）
-- 位置：ReplicatedStorage > Observe > ObserveCharacters
-- 作用：八个结构各一个"人物建造函数"。所有人物共用同一个圆润可爱的基础造型（buildBase），
--       只有道具、姿势和动作不同。函数签名：M.键(model, stageCF, color) → 返回 animate(t, pivot)。
--       stageCF：人物脚下中心的位置和朝向，局部 -Z 是人物正面（朝向镜头），局部 +X 在画面左侧。
--       animate 每帧被调用：t = 秒数，pivot = 整个人物当前的位置（含轻轻晃动）。
local M = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- ===== 基础零件 =====
local function newPart(parent, name, size, cf, color, shape, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then p.Shape = shape end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function box(parent, name, size, cf, color, material)
	return newPart(parent, name, size, cf, color, nil, material)
end
local function ball(parent, name, d, cf, color, material)
	return newPart(parent, name, Vector3.new(d, d, d), cf, color, Enum.PartType.Ball, material)
end
-- 圆面朝向局部 Z 的圆盘（盾牌、镜片、螺旋桨光圈）
local function discZ(parent, name, d, thickness, cf, color, material)
	return newPart(parent, name, Vector3.new(thickness, d, d),
		cf * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder, material)
end
-- 圆面朝上的圆盘（底座、帽檐、齿轮）
local function discY(parent, name, d, thickness, cf, color, material)
	return newPart(parent, name, Vector3.new(thickness, d, d),
		cf * CFrame.Angles(0, 0, math.rad(90)), color, Enum.PartType.Cylinder, material)
end
-- 两点之间的圆润肢体，返回三个零件
local function limb(parent, name, a, b, thickness, color)
	return {
		newPart(parent, name, Vector3.new((b - a).Magnitude, thickness, thickness),
			CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder),
		ball(parent, name .. "CapA", thickness, CFrame.new(a), color),
		ball(parent, name .. "CapB", thickness, CFrame.new(b), color),
	}
end

-- ===== 动画分组：一组零件绕一个支点一起运动 =====
local function group(stage, pivotLocal) return { stage = stage, pivot = pivotLocal, items = {} } end
local function track(g, part)
	g.items[#g.items + 1] = { part = part, rel = g.stage:ToObjectSpace(part.CFrame) }
	return part
end
local function trackAll(g, parts)
	for _, p in ipairs(parts) do track(g, p) end
end
local function applyGroup(g, mainPivot, animCF)
	local base = mainPivot * g.pivot * animCF * g.pivot:Inverse()
	for _, it in ipairs(g.items) do it.part.CFrame = base * it.rel end
end

-- ===== 统一的基础角色：脚、圆身体、大圆头、眼睛、腮红、微笑。总高约 5.3 =====
-- 返回 C(x,y,z)=局部→世界 CFrame，V(x,y,z)=局部→世界 Vector3，light=较浅的辅助色
local function buildBase(model, stage, color)
	local function C(x, y, z) return stage * CFrame.new(x, y, z) end
	local function V(x, y, z) return stage:PointToWorldSpace(Vector3.new(x, y, z)) end
	local light = color:Lerp(Color3.new(1, 1, 1), 0.35)

	for _, sx in ipairs({ -1, 1 }) do
		ball(model, "Foot", 0.9, C(sx * 0.6, 0.45, -0.1), light)
	end
	ball(model, "Body", 2.3, C(0, 1.75, 0.1), color)
	ball(model, "Head", 2.5, C(0, 4.0, 0), color)
	ball(model, "HeadTuft", 0.45, C(0.15, 5.3, 0), light)

	for _, sx in ipairs({ -1, 1 }) do
		ball(model, "Eye", 0.42, C(sx * 0.55, 4.15, -1.12), rgb(45, 40, 60))
		ball(model, "EyeShine", 0.15, C(sx * 0.5, 4.25, -1.28), Color3.new(1, 1, 1))
		local cheek = ball(model, "Cheek", 0.4, C(sx * 0.85, 3.75, -0.88), rgb(255, 160, 165))
		cheek.Transparency = 0.2
	end
	for _, x in ipairs({ -0.3, -0.15, 0, 0.15, 0.3 }) do -- 微笑：中间低、两端高
		local y = 3.62 + x * x * 3
		local z = -math.sqrt(1.5625 - x * x - (y - 4.0) ^ 2) - 0.02
		ball(model, "Smile", 0.13, C(x, y, z), rgb(90, 50, 60))
	end
	return C, V, light
end

-- 手臂：从肩膀到手，返回手臂零件和手
local function arm(model, V, C, sx, hand, color, light, thick)
	local parts = limb(model, "Arm", V(sx * 1.05, 2.5, 0.05), V(hand.X, hand.Y, hand.Z), thick or 0.6, color)
	local h = ball(model, "Hand", 0.8, C(hand.X, hand.Y, hand.Z), light)
	return parts, h
end

local function hide(list)
	for _, p in ipairs(list) do p.Transparency = 1 end
end

-- =====================================================================
-- 1. Capsule：双手举着大盾牌（Protection）
--    动作：盾牌一下一下向前顶，像在挡住外面的东西
-- =====================================================================
function M.Capsule(model, stage, color)
	local C, V, light = buildBase(model, stage, color)
	local gold = rgb(235, 190, 95)
	local g = group(stage, CFrame.new(0, 1.85, -2.0))

	track(g, discZ(model, "ShieldRim", 3.5, 0.3, C(0, 1.85, -2.0), gold))
	track(g, discZ(model, "ShieldFace", 3.1, 0.34, C(0, 1.85, -2.06), rgb(252, 238, 215)))
	track(g, ball(model, "ShieldBoss", 1.1, C(0, 1.85, -2.25), color))
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		track(g, ball(model, "ShieldStud", 0.22, C(math.cos(a) * 1.5, 1.85 + math.sin(a) * 1.5, -2.25), gold))
	end
	local shine = box(model, "ShieldShine", Vector3.new(0.18, 1.2, 0.04),
		C(-0.85, 2.3, -2.25) * CFrame.Angles(0, 0, math.rad(-25)), Color3.new(1, 1, 1))
	shine.Transparency = 0.5
	track(g, shine)

	for _, sx in ipairs({ -1, 1 }) do
		local _, hand = arm(model, V, C, sx, Vector3.new(sx * 1.5, 2.3, -1.95), color, light)
		track(g, hand)
	end

	return function(t, pivot)
		local push = 0.5 + 0.5 * math.sin(t * 2.4)
		applyGroup(g, pivot, CFrame.new(0, 0, -0.14 * push) * CFrame.Angles(0, 0, math.sin(t * 1.5) * 0.03))
	end
end

-- =====================================================================
-- 2. Cell Wall：双手把一块巨大的砖墙板举过头顶（Support）
--    动作：板子因为很重而微微发抖，脸旁掉汗滴
-- =====================================================================
function M.CellWall(model, stage, color)
	local C, V, light = buildBase(model, stage, color)
	local brick, mortar = rgb(205, 150, 110), rgb(240, 225, 200)
	local B = C(0, 6.6, -1.5) * CFrame.Angles(math.rad(-15), 0, 0) -- 板面略向下倾，镜头看得到砖面
	local g = group(stage, CFrame.new(0, 6.6, -1.5))

	track(g, box(model, "Board", Vector3.new(5, 2, 0.5), B, brick))
	local function line(size, x, y)
		track(g, box(model, "Mortar", size, B * CFrame.new(x, y, -0.26), mortar))
	end
	for _, y in ipairs({ -0.5, 0, 0.5 }) do line(Vector3.new(4.9, 0.06, 0.04), 0, y) end
	local rows = {
		{ 0.75, { -1.25, 0, 1.25 } }, { 0.25, { -1.875, -0.625, 0.625, 1.875 } },
		{ -0.25, { -1.25, 0, 1.25 } }, { -0.75, { -1.875, -0.625, 0.625, 1.875 } },
	}
	for _, r in ipairs(rows) do
		for _, x in ipairs(r[2]) do line(Vector3.new(0.06, 0.5, 0.04), x, r[1]) end
	end

	for _, sx in ipairs({ -1, 1 }) do
		local _, hand = arm(model, V, C, sx, Vector3.new(sx * 2.1, 5.55, -1.3), color, light)
		track(g, hand)
	end

	local sweat = ball(model, "Sweat", 0.28, C(1.35, 4.5, -0.95), rgb(160, 215, 245))
	return function(t, pivot)
		local strain = math.abs(math.sin(t * 2.2))
		applyGroup(g, pivot, CFrame.new(math.sin(t * 17) * 0.03, -0.05 - 0.07 * strain, 0))
		local f = (t * 0.9) % 1
		sweat.CFrame = pivot * CFrame.new(1.35, 4.5 - f * 1.5, -0.95)
		sweat.Transparency = f * f
	end
end

-- =====================================================================
-- 3. Plasma Membrane：站在小门旁检查物质（Transport）
--    动作：蓝色/黄色的有用物质被放行（绿灯），红色带刺的物质被挡回去（红灯 + 红叉）
-- =====================================================================
function M.PlasmaMembrane(model, stage, color)
	local C, V, light = buildBase(model, stage, color)

	-- 门：两根由小圆珠叠成的门柱（像膜）+ 横梁 + 红绿灯
	for _, x in ipairs({ 1.5, 3.9 }) do
		for i = 0, 6 do
			ball(model, "PostBead", 0.55, C(x, 0.3 + i * 0.5, 0), i % 2 == 0 and color or light)
		end
	end
	box(model, "GateBeam", Vector3.new(3.2, 0.3, 0.5), C(2.7, 3.7, 0), light)
	local greenLamp = ball(model, "GreenLamp", 0.5, C(3.4, 4.1, 0), rgb(70, 110, 80))
	local redLamp = ball(model, "RedLamp", 0.5, C(2.0, 4.1, 0), rgb(120, 70, 70))

	-- 检查员的记录板（左手）和指向大门的手（右手）
	local board = C(-0.3, 2.45, -1.6) * CFrame.Angles(math.rad(15), 0, 0)
	box(model, "Clipboard", Vector3.new(1.0, 1.3, 0.1), board, rgb(190, 145, 95))
	box(model, "ClipboardPaper", Vector3.new(0.8, 1.05, 0.04), board * CFrame.new(0, -0.03, -0.07), rgb(252, 252, 250))
	for k = 1, 3 do
		box(model, "PaperLine", Vector3.new(0.55, 0.05, 0.02), board * CFrame.new(0, 0.3 - k * 0.22, -0.1), rgb(160, 160, 170))
	end
	arm(model, V, C, -1, Vector3.new(-0.9, 2.2, -1.55), color, light)
	local pointG = group(stage, CFrame.new(1.05, 2.5, 0.05))
	local armParts, hand = arm(model, V, C, 1, Vector3.new(2.0, 2.8, -0.9), color, light)
	trackAll(pointG, armParts)
	track(pointG, hand)

	-- 三种"物质"：两个放行，一个被拒绝
	local blue = ball(model, "ItemBlue", 0.6, C(5.4, 1.2, 2.6), rgb(100, 175, 245))
	local yellow = ball(model, "ItemYellow", 0.6, C(5.4, 1.2, 2.6), rgb(255, 205, 80))
	local red = ball(model, "ItemRed", 0.6, C(5.4, 1.2, 2.6), rgb(235, 85, 80))
	local spikes = {}
	for i = 1, 6 do spikes[i] = ball(model, "Spike", 0.2, C(5.4, 1.2, 2.6), rgb(170, 50, 50)) end
	local spikeDirs = {
		Vector3.new(0.38, 0, 0), Vector3.new(-0.38, 0, 0), Vector3.new(0, 0.38, 0),
		Vector3.new(0, -0.38, 0), Vector3.new(0, 0, 0.38), Vector3.new(0, 0, -0.38),
	}
	local crossA = box(model, "CrossA", Vector3.new(0.9, 0.14, 0.14), C(4.4, 2.7, 0.4) * CFrame.Angles(0, 0, math.rad(45)), rgb(235, 70, 70))
	local crossB = box(model, "CrossB", Vector3.new(0.9, 0.14, 0.14), C(4.4, 2.7, 0.4) * CFrame.Angles(0, 0, math.rad(-45)), rgb(235, 70, 70))
	local items = { blue, yellow, red, crossA, crossB }
	for _, s in ipairs(spikes) do items[#items + 1] = s end
	hide(items)

	local P0, P1, P2 = Vector3.new(5.4, 1.2, 2.6), Vector3.new(2.7, 1.2, 0), Vector3.new(0.4, 1.2, -2.4)
	local function pathPos(s)
		if s < 0.5 then return P0:Lerp(P1, s / 0.5) end
		return P1:Lerp(P2, (s - 0.5) / 0.5)
	end

	return function(t, pivot)
		hide(items)
		local u = t % 8
		local greenOn, redOn = false, false

		local function pass(part, s)
			part.CFrame = pivot * CFrame.new(pathPos(s))
			part.Transparency = s > 0.85 and (s - 0.85) / 0.15 or 0
		end
		if u < 2.4 then
			pass(blue, u / 2.4)
			greenOn = true
		elseif u >= 3 and u < 5.4 then
			pass(yellow, (u - 3) / 2.4)
			greenOn = true
		elseif u >= 6 then
			local s = (u - 6) / 2
			local k = s < 0.5 and s / 0.5 or (1 - s) / 0.5 -- 靠近到大门，再被弹回
			local pos = P0:Lerp(Vector3.new(4.3, 1.2, 0.9), k)
			red.CFrame = pivot * CFrame.new(pos)
			red.Transparency = 0
			for i, sp in ipairs(spikes) do
				sp.CFrame = pivot * CFrame.new(pos + spikeDirs[i])
				sp.Transparency = 0
			end
			redOn = true
			if s > 0.45 then
				crossA.Transparency, crossB.Transparency = 0, 0
				crossA.CFrame = pivot * CFrame.new(4.4, 2.7, 0.4) * CFrame.Angles(0, 0, math.rad(45))
				crossB.CFrame = pivot * CFrame.new(4.4, 2.7, 0.4) * CFrame.Angles(0, 0, math.rad(-45))
			end
		end
		greenLamp.Color = greenOn and rgb(90, 215, 125) or rgb(70, 110, 80)
		redLamp.Color = redOn and rgb(245, 90, 80) or rgb(120, 70, 70)
		applyGroup(pointG, pivot, CFrame.Angles(0, 0, math.sin(t * 2.2) * 0.07))
	end
end

-- =====================================================================
-- 4. DNA (Nucleoid)：捧着一本发光的说明书，旁边是旋转的 DNA 双螺旋（Genetic Information）
--    动作：书页发出柔和的光，光点缓缓升起，双螺旋不停转动
-- =====================================================================
function M.Nucleoid(model, stage, color)
	local C, V, light = buildBase(model, stage, color)

	local Bk = C(0, 2.4, -1.75) * CFrame.Angles(math.rad(20), 0, 0)
	box(model, "BookCover", Vector3.new(2.7, 1.75, 0.1), Bk * CFrame.new(0, 0, 0.12), rgb(190, 140, 70))
	for _, sx in ipairs({ -1, 1 }) do
		local pg = Bk * CFrame.new(sx * 0.6, 0, 0.02) * CFrame.Angles(0, sx * math.rad(12), 0) -- 书页微微合拢成 V 形
		box(model, "Page", Vector3.new(1.2, 1.55, 0.08), pg, rgb(255, 246, 215))
		local glow = box(model, "PageGlow", Vector3.new(1.2, 1.55, 0.03), pg * CFrame.new(0, 0, -0.055), rgb(255, 238, 160), Enum.Material.Neon)
		glow.Transparency = 0.65
		for k = 1, 4 do
			box(model, "TextLine", Vector3.new(0.85, 0.05, 0.02), pg * CFrame.new(0, 0.5 - k * 0.25, -0.075), rgb(170, 150, 120))
		end
	end
	local lampPart = newPart(model, "BookLight", Vector3.new(1, 1, 1), C(0, 2.9, -2.4), Color3.new(1, 1, 1))
	lampPart.Transparency = 1
	local pl = Instance.new("PointLight")
	pl.Color = rgb(255, 235, 170)
	pl.Brightness = 1
	pl.Range = 8
	pl.Shadows = false
	pl.Parent = lampPart

	for _, sx in ipairs({ -1, 1 }) do
		arm(model, V, C, sx, Vector3.new(sx * 1.4, 2.0, -1.65), color, light)
	end

	local sparks = {}
	for i = 1, 5 do
		sparks[i] = { p = ball(model, "Spark", 0.14, C(0, 3, -1.75), rgb(255, 240, 170), Enum.Material.Neon), phase = i / 5, x = (i - 3) * 0.35 }
	end

	-- DNA 双螺旋
	local HX, HZ, R, STEPS = 3.0, -0.4, 0.7, 16
	discY(model, "HelixBase", 1.8, 0.16, C(HX, 0.08, HZ), light)
	local helix = {}
	for i = 0, STEPS - 1 do
		helix[i] = {
			a = ball(model, "StrandA", 0.3, C(HX, 1, HZ), rgb(100, 190, 225)),
			b = ball(model, "StrandB", 0.3, C(HX, 1, HZ), rgb(240, 150, 150)),
			r = box(model, "Rung", Vector3.new(0.07, 0.07, R * 2), C(HX, 1, HZ), rgb(250, 245, 235)),
		}
	end

	return function(t, pivot)
		for i = 0, STEPS - 1 do
			local ang = i * 0.65 + t * 1.4
			local y = 0.6 + i * 0.28
			local pa = pivot * Vector3.new(HX + math.cos(ang) * R, y, HZ + math.sin(ang) * R)
			local pb = pivot * Vector3.new(HX - math.cos(ang) * R, y, HZ - math.sin(ang) * R)
			local h = helix[i]
			h.a.CFrame = CFrame.new(pa)
			h.b.CFrame = CFrame.new(pb)
			h.r.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
		end
		for _, s in ipairs(sparks) do
			local f = (t * 0.5 + s.phase) % 1
			s.p.CFrame = pivot * CFrame.new(s.x, 2.8 + f * 1.6, -1.8)
			s.p.Transparency = f * f
		end
	end
end

-- =====================================================================
-- 5. Ribosome：戴着安全帽的小工厂工人（Protein Production）
--    动作：一颗颗彩色零件从零件盒飞到工作台上串成一条链，工人挥着小锤子，旁边齿轮转动
-- =====================================================================
function M.Ribosome(model, stage, color)
	local C, V, light = buildBase(model, stage, color)
	local yellow = rgb(255, 205, 70)

	-- 安全帽
	ball(model, "HatDome", 2.7, C(0, 5.4, 0), yellow)
	discY(model, "HatBrim", 2.9, 0.14, C(0, 4.62, 0), yellow)
	ball(model, "HatBadge", 0.4, C(0, 5.5, -1.3), color)

	-- 工作台
	box(model, "TableTop", Vector3.new(6, 0.2, 1.5), C(0.8, 1.55, -2.0), rgb(215, 180, 135))
	for _, x in ipairs({ -1.9, 3.5 }) do
		for _, z in ipairs({ -2.55, -1.45 }) do
			box(model, "TableLeg", Vector3.new(0.25, 1.45, 0.25), C(x, 0.72, z), rgb(180, 145, 105))
		end
	end

	-- 零件盒 + 里面剩下的零件
	local beadColors = { rgb(245, 140, 130), rgb(255, 215, 90), rgb(130, 215, 170), rgb(190, 160, 235), rgb(130, 195, 245) }
	box(model, "PartsBin", Vector3.new(1.3, 0.5, 0.9), C(2.0, 1.9, -2.0), rgb(235, 235, 240))
	for i = 1, 4 do
		box(model, "SparePart", Vector3.new(0.28, 0.28, 0.28),
			C(1.6 + (i - 1) * 0.27, 2.29, -2.0 + ((i % 2) - 0.5) * 0.3), beadColors[i])
	end

	-- 会被串起来的五颗珠子 + 四根连接杆
	local beads, links = {}, {}
	for k = 1, 5 do
		beads[k] = ball(model, "Bead", 0.45, C(2.0, 2.35, -2.0), beadColors[k])
		beads[k].Transparency = 1
	end
	for k = 1, 4 do
		links[k] = box(model, "Link", Vector3.new(0.3, 0.08, 0.08), C(0, 1.88, -2.0), rgb(250, 250, 250))
		links[k].Transparency = 1
	end
	local function slot(k) return Vector3.new(-1.4 + (k - 1) * 0.7, 1.88, -2.0) end
	local BIN = Vector3.new(2.0, 2.35, -2.0)

	-- 左手停在珠链上方；右手拿小锤子
	arm(model, V, C, -1, Vector3.new(-0.9, 2.1, -1.7), color, light)
	local hammerG = group(stage, CFrame.new(0.9, 2.3, -1.6))
	local armParts, hand = arm(model, V, C, 1, Vector3.new(0.9, 2.3, -1.6), color, light)
	trackAll(hammerG, armParts)
	track(hammerG, hand)
	track(hammerG, box(model, "HammerHandle", Vector3.new(0.14, 0.9, 0.14), C(0.9, 2.75, -1.6), rgb(170, 125, 85)))
	track(hammerG, box(model, "HammerHead", Vector3.new(0.55, 0.3, 0.3), C(0.9, 3.25, -1.6), rgb(150, 155, 170)))

	-- 齿轮
	local gearG = group(stage, CFrame.new(3.1, 1.75, -2.0))
	track(gearG, discY(model, "Gear", 1.0, 0.2, C(3.1, 1.75, -2.0), rgb(170, 175, 190)))
	track(gearG, ball(model, "GearHub", 0.3, C(3.1, 1.85, -2.0), rgb(120, 125, 140)))
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		track(gearG, box(model, "GearTooth", Vector3.new(0.2, 0.2, 0.2),
			C(3.1 + math.cos(a) * 0.55, 1.75, -2.0 + math.sin(a) * 0.55) * CFrame.Angles(0, -a, 0), rgb(170, 175, 190)))
	end

	return function(t, pivot)
		local u = t % 9
		for k = 1, 5 do
			local depart = 0.6 + (k - 1) * 1.3
			local s = math.clamp((u - depart) / 0.9, 0, 1)
			local bead = beads[k]
			if u < depart then
				bead.Transparency = 1
			else
				bead.Transparency = 0
				local pos = BIN:Lerp(slot(k), s)
				local lift = math.sin(math.pi * s) * 0.9
				if u > 7.6 and u < 8.4 then lift = lift + 0.15 * math.sin((u - 7.6) / 0.8 * math.pi) end -- 完成时一起蹦一下
				bead.CFrame = pivot * CFrame.new(pos.X, pos.Y + lift, pos.Z)
			end
		end
		for k = 1, 4 do
			local arrived = 0.6 + k * 1.3 + 0.9
			local link = links[k]
			if u >= arrived then
				link.Transparency = 0
				local mid = (slot(k) + slot(k + 1)) / 2
				link.CFrame = pivot * CFrame.new(mid)
			else
				link.Transparency = 1
			end
		end
		applyGroup(hammerG, pivot, CFrame.Angles(math.sin(t * 3.2) * 0.45, 0, 0))
		applyGroup(gearG, pivot, CFrame.Angles(0, t * 2.5, 0))
	end
end

-- =====================================================================
-- 6. Mesosome：拿着放大镜观察一段向内折叠的膜（Traditional Model）
--    表现：折叠的膜画在一块泛黄的"旧教科书挂图"上，下面写着 Older model，头顶飘着一个问号
--    ——强调它是旧模型里的结构，不是现代细菌里普遍存在的真实结构
--    动作：放大镜轻轻晃动，问号上下浮动
-- =====================================================================
function M.Mesosome(model, stage, color)
	local C, V, light = buildBase(model, stage, color)
	local sepia, brown = rgb(236, 222, 188), rgb(150, 110, 75)

	discY(model, "Pedestal", 1.5, 1.1, C(3.0, 0.55, -1.5), rgb(205, 185, 150))
	box(model, "PlateStand", Vector3.new(0.2, 0.7, 0.2), C(3.0, 1.35, -1.5), brown)
	local PL = C(3.0, 2.5, -1.5) * CFrame.Angles(math.rad(12), 0, 0) -- 微微后仰，镜头从上方看得到
	box(model, "PlateFrame", Vector3.new(2.9, 2.1, 0.16), PL * CFrame.new(0, 0, 0.04), brown)
	box(model, "Plate", Vector3.new(2.6, 1.8, 0.12), PL, sepia)
	for layer, y in ipairs({ 0.3, -0.25 }) do -- 两条锯齿 = 向内折叠的膜（侧面图）
		for i = 0, 4 do
			local ang = (i % 2 == 0 and 1 or -1) * math.rad(45)
			box(model, "FoldedMembrane", Vector3.new(0.56, 0.14, 0.3),
				PL * CFrame.new(-0.79 + i * 0.396, y, -0.12) * CFrame.Angles(0, 0, ang), layer == 1 and color or light)
		end
	end

	local plaque = box(model, "Plaque", Vector3.new(1.5, 0.42, 0.06), C(3.0, 0.62, -2.28), rgb(245, 235, 210))
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 60
	sg.Parent = plaque
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Text = "Older model"
	tl.TextScaled = true
	tl.Font = Enum.Font.FredokaOne
	tl.TextColor3 = brown
	tl.Parent = sg

	local qSign = box(model, "QuestionSign", Vector3.new(0.9, 0.9, 0.1), C(3.0, 4.5, -1.5), rgb(255, 225, 130))
	local sg2 = Instance.new("SurfaceGui")
	sg2.Face = Enum.NormalId.Front
	sg2.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg2.PixelsPerStud = 60
	sg2.Parent = qSign
	local q = Instance.new("TextLabel")
	q.Size = UDim2.fromScale(1, 1)
	q.BackgroundTransparency = 1
	q.Text = "?"
	q.TextScaled = true
	q.Font = Enum.Font.FredokaOne
	q.TextColor3 = brown
	q.Parent = sg2

	-- 右臂举着放大镜
	arm(model, V, C, 1, Vector3.new(1.5, 2.8, -1.3), color, light)
	local magG = group(stage, CFrame.new(1.5, 2.8, -1.3))
	local handle = limb(model, "MagHandle", V(1.5, 2.8, -1.3), V(2.0, 3.35, -1.85), 0.22, brown)
	trackAll(magG, handle)
	local glass = discZ(model, "MagGlass", 1.6, 0.06, C(2.3, 3.7, -2.1), rgb(170, 225, 245))
	glass.Transparency = 0.5
	track(magG, glass)
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		track(magG, ball(model, "MagRim", 0.2, C(2.3 + math.cos(a) * 0.85, 3.7 + math.sin(a) * 0.85, -2.1), brown))
	end
	arm(model, V, C, -1, Vector3.new(-1.0, 2.2, -1.2), color, light) -- 左手自然下垂

	return function(t, pivot)
		applyGroup(magG, pivot, CFrame.new(math.sin(t * 1.3) * 0.2, math.cos(t * 1.7) * 0.1, 0) * CFrame.Angles(0, 0, math.sin(t * 1.3) * 0.05))
		qSign.CFrame = pivot * CFrame.new(3.0, 4.5 + math.sin(t * 2) * 0.15, -1.5)
	end
end

-- =====================================================================
-- 7. Cytoplasm：站在充满水滴和小颗粒的环境里（Reaction Environment）
--    动作：张开双臂轻轻摆动；水滴和彩色小颗粒在周围缓缓漂浮
-- =====================================================================
function M.Cytoplasm(model, stage, color)
	local C, V, light = buildBase(model, stage, color)

	local bubble = ball(model, "WaterBubble", 8.5, C(0, 3.0, 0), rgb(175, 215, 240))
	bubble.Transparency = 0.86
	local puddle = discY(model, "Puddle", 6.2, 0.12, C(0, 0.08, 0), rgb(165, 210, 240))
	puddle.Transparency = 0.35

	local armGroups = {}
	for _, sx in ipairs({ -1, 1 }) do
		local g = group(stage, CFrame.new(sx * 1.05, 2.5, 0.05))
		trackAll(g, limb(model, "Arm", V(sx * 1.05, 2.5, 0.05), V(sx * 2.3, 3.5, -0.3), 0.6, color))
		track(g, ball(model, "Hand", 0.8, C(sx * 2.3, 3.5, -0.3), light))
		armGroups[#armGroups + 1] = { g = g, sx = sx }
	end

	local rng = Random.new(5)
	local colors = { rgb(245, 140, 130), rgb(255, 215, 90), rgb(130, 215, 170), rgb(190, 160, 235) }
	local floaters = {}
	local function addFloater(d, col, transp, rMin, rMax)
		local ang, rad = rng:NextNumber(0, 6.283), rng:NextNumber(rMin, rMax)
		local base = Vector3.new(math.cos(ang) * rad, rng:NextNumber(0.8, 5.2), math.sin(ang) * rad)
		local p = ball(model, "Floater", d, C(base.X, base.Y, base.Z), col)
		p.Transparency = transp
		floaters[#floaters + 1] = {
			p = p, base = base, a = rng:NextNumber(0.6, 1.6), b = rng:NextNumber(0.5, 1.4), ph = rng:NextNumber(0, 6.283),
		}
	end
	for _ = 1, 14 do addFloater(rng:NextNumber(0.3, 0.7), rgb(150, 205, 245), 0.3, 1.9, 3.0) end         -- 水滴
	for _ = 1, 18 do addFloater(rng:NextNumber(0.16, 0.26), colors[rng:NextInteger(1, #colors)], 0, 1.9, 3.0) end -- 小颗粒

	return function(t, pivot)
		for _, a in ipairs(armGroups) do
			applyGroup(a.g, pivot, CFrame.Angles(0, 0, a.sx * math.sin(t * 2.0) * 0.12))
		end
		for _, f in ipairs(floaters) do
			local off = Vector3.new(math.sin(t * f.a + f.ph) * 0.35, math.sin(t * f.b + f.ph * 1.7) * 0.5, math.cos(t * f.a * 0.8 + f.ph) * 0.35)
			f.p.CFrame = pivot * CFrame.new(f.base + off)
		end
	end
end

-- =====================================================================
-- 8. Bacterial Flagellum：举着一个旋转的小螺旋桨（Movement）
--    动作：螺旋桨飞速旋转，身后有向后飞的速度线
-- =====================================================================
function M.Flagellum(model, stage, color)
	local C, V, light = buildBase(model, stage, color)
	local wood = rgb(200, 160, 110)

	local hand = Vector3.new(1.55, 2.7, -1.2)
	local hub = Vector3.new(1.9, 4.9, -1.5)
	arm(model, V, C, 1, hand, color, light)
	limb(model, "Stick", V(hand.X, hand.Y, hand.Z), V(hub.X, hub.Y, hub.Z), 0.22, wood)
	arm(model, V, C, -1, Vector3.new(-1.0, 2.2, -1.1), color, light) -- 左手自然下垂
	ball(model, "Hub", 0.6, C(hub.X, hub.Y, hub.Z), rgb(250, 240, 220))

	local g = group(stage, CFrame.new(hub))
	for i = 0, 2 do
		local base = C(hub.X, hub.Y, hub.Z) * CFrame.Angles(0, 0, i * math.pi * 2 / 3)
		track(g, box(model, "Blade", Vector3.new(0.45, 1.5, 0.12), base * CFrame.new(0, 0.85, 0.02), i == 0 and color or light))
		track(g, ball(model, "BladeTip", 0.45, base * CFrame.new(0, 1.6, 0.02), i == 0 and color or light))
	end
	local blur = discZ(model, "SpinBlur", 3.6, 0.05, C(hub.X, hub.Y, hub.Z + 0.1), color)
	blur.Transparency = 0.82

	local lines = {}
	for i = 1, 5 do
		local l = box(model, "SpeedLine", Vector3.new(1.3, 0.05, 0.05), C(0, 1.0 + i * 0.8, 0.9), Color3.new(1, 1, 1))
		lines[i] = { p = l, phase = i / 5, y = 1.0 + i * 0.8 }
	end

	return function(t, pivot)
		applyGroup(g, pivot, CFrame.Angles(0, 0, -t * 7))
		for _, l in ipairs(lines) do
			local f = (t * 0.7 + l.phase) % 1
			l.p.CFrame = pivot * CFrame.new(4 - f * 8, l.y, 0.9)
			l.p.Transparency = 0.2 + 0.8 * math.abs(f * 2 - 1) ^ 2
		end
	end
end

return M