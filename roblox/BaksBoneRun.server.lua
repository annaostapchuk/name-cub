--[[
	🐺 BAKS' BONE RUN — Обстакл Бакса 🦴
	-----------------------------------------------
	Оригінальна гра-обстакл (obby) для Roblox.
	Головний герой — лайка Бакс, який загубив свої кісточки.
	Гравець біжить трасою, збирає кісточки, стрибає через лаву,
	і проходить "англійські ворота": треба обрати правильне
	англійське слово, інакше — назад на чекпоінт!

	ЯК ЗАПУСТИТИ:
	1. Відкрий Roblox Studio → New → Baseplate.
	2. У вікні Explorer натисни "+" біля ServerScriptService → Script.
	3. Видали все, що там написано, і встав цей файл повністю.
	4. Натисни Play (F5). Траса збудується сама.
--]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

Players.RespawnTime = 1.5 -- швидке відродження, щоб не нудьгувати

------------------------------------------------------------
-- НАЛАШТУВАННЯ
------------------------------------------------------------
local START = Vector3.new(0, 50, 0) -- де починається траса (високо над Baseplate)

-- Англійські ворота: питання українською, правильна відповідь і дві хибні
local QUIZ = {
	{ q = "Як англійською «собака»?", right = "DOG", wrong = { "CAT", "FROG" } },
	{ q = "Як англійською «кістка»?", right = "BONE", wrong = { "BALL", "BOOK" } },
	{ q = "Як англійською «сніг»?", right = "SNOW", wrong = { "SUN", "SOUP" } },
	{ q = "Як англійською «стрибати»?", right = "JUMP", wrong = { "SLEEP", "EAT" } },
	{ q = "Як англійською «друг»?", right = "FRIEND", wrong = { "FROG", "FORK" } },
	{ q = "Як англійською «швидко»?", right = "FAST", wrong = { "SLOW", "LAST" } },
}

local COLORS = {
	path = Color3.fromRGB(236, 240, 245), -- сніг
	ice = Color3.fromRGB(160, 215, 255),
	lava = Color3.fromRGB(255, 70, 30),
	check = Color3.fromRGB(80, 220, 120),
	bone = Color3.fromRGB(255, 250, 235),
	door = Color3.fromRGB(255, 200, 60),
	wood = Color3.fromRGB(140, 95, 60),
}

------------------------------------------------------------
-- ДОПОМІЖНІ ФУНКЦІЇ
------------------------------------------------------------
local map = Instance.new("Folder")
map.Name = "BaksBoneRun"
map.Parent = workspace

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent or map
	return p
end

local function getHumanoid(hit)
	local model = hit and hit.Parent
	if not model then return nil end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum, model
	end
	return nil
end

local function label(parentPart, text, face, color, size)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = parentPart
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = color or Color3.new(0, 0, 0)
	t.Parent = gui
	return t
end

local function billboard(adornee, text, color)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(260, 60)
	b.StudsOffset = Vector3.new(0, 4, 0)
	b.AlwaysOnTop = false
	b.Adornee = adornee
	b.Parent = adornee
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Parent = b
	return b
end

local function makeKill(p)
	p.Touched:Connect(function(hit)
		local hum = getHumanoid(hit)
		if hum then
			hum.Health = 0
		end
	end)
end

------------------------------------------------------------
-- ГРАВЦІ: статистика і чекпоінти
------------------------------------------------------------
local checkpoints = {} -- [номер] = CFrame
local playerStage = {} -- [player] = номер чекпоінта

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats

	local bones = Instance.new("IntValue")
	bones.Name = "Bones 🦴"
	bones.Value = 0
	bones.Parent = stats

	playerStage[player] = 1

	player.CharacterAdded:Connect(function(char)
		local root = char:WaitForChild("HumanoidRootPart", 5)
		if not root then return end
		task.wait(0.1)
		local cf = checkpoints[playerStage[player] or 1]
		if cf then
			char:PivotTo(cf + Vector3.new(0, 4, 0))
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end
Players.PlayerRemoving:Connect(function(p)
	playerStage[p] = nil
end)

local function addBone(player, amount)
	local stats = player:FindFirstChild("leaderstats")
	local b = stats and stats:FindFirstChild("Bones 🦴")
	if b then
		b.Value = b.Value + amount
	end
end

------------------------------------------------------------
-- ЕЛЕМЕНТИ ТРАСИ
------------------------------------------------------------
local cursor = START -- поточна точка будівництва (рухаємось по +Z)
local stageCount = 0

local function checkpoint(pos)
	stageCount = stageCount + 1
	local n = stageCount
	local pad = part({
		Name = "Checkpoint" .. n,
		Size = Vector3.new(12, 1, 12),
		Position = pos,
		Color = COLORS.check,
		Material = Enum.Material.Neon,
	})
	label(pad, tostring(n), Enum.NormalId.Top, Color3.new(1, 1, 1))
	checkpoints[n] = CFrame.new(pos)

	pad.Touched:Connect(function(hit)
		local hum, model = getHumanoid(hit)
		if not hum then return end
		local player = Players:GetPlayerFromCharacter(model)
		if not player then return end
		if (playerStage[player] or 1) < n then
			playerStage[player] = n
			local s = player.leaderstats:FindFirstChild("Stage")
			if s then s.Value = n end
			-- маленький салют
			local sparkle = Instance.new("Sparkles")
			sparkle.Parent = pad
			Debris:AddItem(sparkle, 1.5)
		end
	end)
	return pad
end

local function bone(pos)
	local b = Instance.new("Model")
	b.Name = "Bone"
	local mid = part({ Size = Vector3.new(2.4, 0.6, 0.6), Position = pos, Color = COLORS.bone, CanCollide = false, Parent = b })
	local endsList = { mid }
	for _, dx in ipairs({ -1.3, 1.3 }) do
		for _, dz in ipairs({ -0.35, 0.35 }) do
			local e = part({
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.8, 0.8, 0.8),
				Position = pos + Vector3.new(dx, 0, dz),
				Color = COLORS.bone,
				CanCollide = false,
				Parent = b,
			})
			table.insert(endsList, e)
		end
	end
	b.PrimaryPart = mid
	b.Parent = map

	local taken = false
	local base = mid.Position
	local t0 = math.random() * 10
	RunService.Heartbeat:Connect(function()
		if not b.Parent then return end
		local t = os.clock() + t0
		b:PivotTo(CFrame.new(base + Vector3.new(0, math.sin(t * 2) * 0.4, 0)) * CFrame.Angles(0, t * 1.5, 0))
	end)

	for _, piece in ipairs(endsList) do
		piece.Touched:Connect(function(hit)
			if taken then return end
			local hum, model = getHumanoid(hit)
			if not hum then return end
			local player = Players:GetPlayerFromCharacter(model)
			if not player then return end
			taken = true
			addBone(player, 1)
			for _, x in ipairs(endsList) do x.Transparency = 1 end
			task.delay(8, function()
				for _, x in ipairs(endsList) do x.Transparency = 0 end
				taken = false
			end)
		end)
	end
end

-- Звичайні стрибки по сніжних острівцях
local function jumpSection(count)
	for i = 1, count do
		cursor = cursor + Vector3.new(math.random(-4, 4), math.random(0, 2), 11)
		part({ Size = Vector3.new(6, 1, 6), Position = cursor, Color = COLORS.path, Material = Enum.Material.Snow })
		if i % 2 == 0 then bone(cursor + Vector3.new(0, 3, 0)) end
	end
end

-- Лава з вузькою крижаною стежкою
local function lavaSection(length)
	local center = cursor + Vector3.new(0, -2, length / 2 + 6)
	local lava = part({ Size = Vector3.new(24, 1, length), Position = center, Color = COLORS.lava, Material = Enum.Material.Neon })
	makeKill(lava)
	local z = cursor.Z + 8
	local x = cursor.X
	while z < cursor.Z + length + 4 do
		part({ Size = Vector3.new(3, 1, 5), Position = Vector3.new(x, cursor.Y - 1, z), Color = COLORS.ice, Material = Enum.Material.Ice })
		x = x + math.random(-3, 3)
		x = math.clamp(x, center.X - 9, center.X + 9)
		z = z + 6
	end
	bone(Vector3.new(x, cursor.Y + 2, z - 6))
	cursor = Vector3.new(x, cursor.Y, cursor.Z + length + 10)
end

-- Платформи, що їздять туди-сюди
local function movingSection(count)
	for i = 1, count do
		cursor = cursor + Vector3.new(0, 0, 12)
		local p = part({ Size = Vector3.new(7, 1, 7), Position = cursor + Vector3.new(-10, 0, 0), Color = COLORS.wood, Material = Enum.Material.WoodPlanks })
		local info = TweenInfo.new(2 + i * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(p, info, { Position = cursor + Vector3.new(10, 0, 0) }):Play()
	end
	cursor = cursor + Vector3.new(0, 0, 12)
end

-- Кришталики, що зникають під лапами
local function vanishSection(count)
	for i = 1, count do
		cursor = cursor + Vector3.new((i % 2 == 0) and 4 or -4, 0, 9)
		local p = part({
			Size = Vector3.new(6, 1, 6),
			Position = cursor,
			Color = Color3.fromHSV((i * 0.12) % 1, 0.5, 1),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
		})
		local busy = false
		p.Touched:Connect(function(hit)
			if busy or not getHumanoid(hit) then return end
			busy = true
			TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 0.9 }):Play()
			task.wait(0.6)
			p.CanCollide = false
			task.wait(2.5)
			p.CanCollide = true
			p.Transparency = 0.2
			busy = false
		end)
	end
end

-- Обертова палиця над платформою (треба перестрибувати)
local function spinnerSection()
	cursor = cursor + Vector3.new(0, 0, 18)
	part({ Size = Vector3.new(26, 1, 26), Position = cursor, Color = COLORS.path, Material = Enum.Material.Snow })
	local pivot = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 3, 3), Color = Color3.fromRGB(60, 60, 70), CFrame = CFrame.new(cursor + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	local bar = part({ Size = Vector3.new(24, 1.2, 1.2), Position = cursor + Vector3.new(0, 1.6, 0), Color = COLORS.lava, Material = Enum.Material.Neon })
	makeKill(bar)
	local center = cursor + Vector3.new(0, 1.6, 0)
	local angle = 0
	RunService.Heartbeat:Connect(function(dt)
		angle = angle + dt * 1.6
		bar.CFrame = CFrame.new(center) * CFrame.Angles(0, angle, 0)
	end)
	bone(cursor + Vector3.new(8, 3, 8))
	bone(cursor + Vector3.new(-8, 3, -8))
	cursor = cursor + Vector3.new(0, 0, 16)
	part({ Size = Vector3.new(6, 1, 6), Position = cursor, Color = COLORS.path, Material = Enum.Material.Snow })
	return pivot
end

-- Англійські ворота: три двері, правильна — пропускає
local quizIndex = 0
local function quizSection()
	quizIndex = quizIndex % #QUIZ + 1
	local q = QUIZ[quizIndex]

	cursor = cursor + Vector3.new(0, 0, 14)
	part({ Size = Vector3.new(30, 1, 22), Position = cursor, Color = COLORS.path, Material = Enum.Material.Snow })

	-- табличка з питанням
	local sign = part({ Size = Vector3.new(24, 5, 1), Position = cursor + Vector3.new(0, 15, 5.2), Color = COLORS.wood, Material = Enum.Material.WoodPlanks })
	label(sign, q.q, Enum.NormalId.Front, Color3.new(1, 1, 1))
	label(sign, q.q, Enum.NormalId.Back, Color3.new(1, 1, 1))

	-- перемішуємо варіанти
	local answers = { { text = q.right, ok = true } }
	for _, w in ipairs(q.wrong) do table.insert(answers, { text = w, ok = false }) end
	for i = #answers, 2, -1 do
		local j = math.random(1, i)
		answers[i], answers[j] = answers[j], answers[i]
	end

	-- стіна між дверима
	part({ Size = Vector3.new(30, 12, 1), Position = cursor + Vector3.new(0, 18.5, 6), Color = COLORS.ice, Material = Enum.Material.Ice })
	for _, x in ipairs({ -15, -5, 5, 15 }) do
		part({ Size = Vector3.new(1, 12, 1), Position = cursor + Vector3.new(x, 6.5, 6), Color = COLORS.ice, Material = Enum.Material.Ice })
	end

	for i, a in ipairs(answers) do
		local x = (i - 2) * 10
		local door = part({
			Name = "Door_" .. a.text,
			Size = Vector3.new(9, 12, 1),
			Position = cursor + Vector3.new(x, 6.5, 6),
			Color = COLORS.door,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.15,
			CanCollide = not a.ok, -- правильні двері пропускають крізь себе
		})
		label(door, a.text, Enum.NormalId.Front, Color3.fromRGB(40, 30, 80))
		label(door, a.text, Enum.NormalId.Back, Color3.fromRGB(40, 30, 80))

		local cooldown = {}
		door.Touched:Connect(function(hit)
			local hum, model = getHumanoid(hit)
			if not hum or cooldown[model] then return end
			cooldown[model] = true
			task.delay(1.5, function() cooldown[model] = nil end)
			if a.ok then
				local player = Players:GetPlayerFromCharacter(model)
				if player then addBone(player, 3) end
				local fx = Instance.new("Sparkles")
				fx.SparkleColor = Color3.fromRGB(80, 255, 120)
				fx.Parent = door
				Debris:AddItem(fx, 1.5)
				billboard(door, "Correct! +3 🦴", Color3.fromRGB(80, 255, 120))
				task.delay(1.5, function()
					local g = door:FindFirstChildOfClass("BillboardGui")
					if g then g:Destroy() end
				end)
			else
				door.Color = Color3.fromRGB(255, 80, 80)
				task.delay(1, function() door.Color = COLORS.door end)
				hum.Health = 0 -- назад на чекпоінт
			end
		end)
	end

	cursor = cursor + Vector3.new(0, 0, 8) -- лишаємось на платформі за дверима
end

-- Фінал: Бакс чекає з трофеєм
local function buildBaks(pos)
	local dog = Instance.new("Model")
	dog.Name = "Baks"
	local grey = Color3.fromRGB(110, 110, 120)
	local white = Color3.fromRGB(245, 245, 245)
	local body = part({ Size = Vector3.new(3, 3, 6), Position = pos + Vector3.new(0, 3.5, 0), Color = grey, Parent = dog })
	part({ Size = Vector3.new(2.6, 1, 5.4), Position = pos + Vector3.new(0, 2.3, 0), Color = white, Parent = dog })
	for _, o in ipairs({ Vector3.new(-1, 1, -2), Vector3.new(1, 1, -2), Vector3.new(-1, 1, 2), Vector3.new(1, 1, 2) }) do
		part({ Size = Vector3.new(0.9, 2, 0.9), Position = pos + o, Color = white, Parent = dog })
	end
	local head = part({ Size = Vector3.new(2.6, 2.6, 2.6), Position = pos + Vector3.new(0, 5.5, -3.6), Color = grey, Parent = dog })
	part({ Size = Vector3.new(1.4, 1.1, 1.4), Position = pos + Vector3.new(0, 5, -5.3), Color = white, Parent = dog })
	part({ Size = Vector3.new(0.5, 0.4, 0.3), Position = pos + Vector3.new(0, 5.4, -6.05), Color = Color3.new(0, 0, 0), Parent = dog })
	for _, sx in ipairs({ -0.7, 0.7 }) do
		part({ Size = Vector3.new(0.7, 1.4, 0.4), Position = pos + Vector3.new(sx, 7.4, -3.6), Color = grey, Parent = dog }) -- вуха-трикутнички
		part({ Size = Vector3.new(0.4, 0.4, 0.2), Position = pos + Vector3.new(sx * 0.8, 6, -4.95), Color = Color3.fromRGB(80, 160, 255), Material = Enum.Material.Neon, Parent = dog }) -- очі
	end
	-- хвіст бубликом, як у справжньої лайки
	local tail = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), Position = pos + Vector3.new(0, 5.6, 3.2), Color = white, Parent = dog })
	dog.PrimaryPart = body
	dog.Parent = map
	billboard(head, "Бакс: Thank you, friend! 🐾", Color3.fromRGB(255, 230, 120))

	-- Бакс радісно махає хвостом
	local tailBase = tail.Position
	RunService.Heartbeat:Connect(function()
		tail.Position = tailBase + Vector3.new(math.sin(os.clock() * 10) * 0.5, 0, 0)
	end)
	return dog
end

local function finish()
	cursor = cursor + Vector3.new(0, 0, 18)
	local plat = part({ Size = Vector3.new(36, 1, 36), Position = cursor, Color = Color3.fromRGB(255, 215, 90), Material = Enum.Material.Neon })
	buildBaks(cursor + Vector3.new(-8, 0.5, 6))

	local trophy = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(cursor + Vector3.new(6, 3, 6)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Foil })
	billboard(trophy, "🏆 FINISH! Торкнись кубка!", Color3.fromRGB(255, 255, 255))

	local winners = {}
	trophy.Touched:Connect(function(hit)
		local hum, model = getHumanoid(hit)
		if not hum then return end
		local player = Players:GetPlayerFromCharacter(model)
		if not player or winners[player] then return end
		winners[player] = true
		addBone(player, 25)
		local fire = Instance.new("Fire")
		fire.Color = Color3.fromRGB(255, 220, 80)
		fire.Parent = model:FindFirstChild("HumanoidRootPart")
		Debris:AddItem(fire, 4)
		-- конфеті
		for _ = 1, 40 do
			local c = Instance.new("Part")
			c.Size = Vector3.new(0.5, 0.1, 0.5)
			c.Color = Color3.fromHSV(math.random(), 0.8, 1)
			c.Material = Enum.Material.Neon
			c.CanCollide = false
			c.Position = trophy.Position + Vector3.new(math.random(-6, 6), 8, math.random(-6, 6))
			c.Parent = map
			Debris:AddItem(c, 4)
		end
		local msg = Instance.new("Message")
		msg.Text = player.DisplayName .. " знайшов усі кісточки Бакса! 🐺🦴 Well done!"
		msg.Parent = workspace
		Debris:AddItem(msg, 4)
	end)

	-- телепорт назад на старт
	local back = part({ Size = Vector3.new(6, 1, 6), Position = cursor + Vector3.new(12, 1, -12), Color = Color3.fromRGB(150, 90, 255), Material = Enum.Material.Neon })
	billboard(back, "↩ Ще раз!", Color3.fromRGB(220, 200, 255))
	back.Touched:Connect(function(hit)
		local hum, model = getHumanoid(hit)
		if not hum then return end
		model:PivotTo(CFrame.new(START + Vector3.new(0, 5, 0)))
	end)
	return plat
end

------------------------------------------------------------
-- БУДУЄМО ТРАСУ
------------------------------------------------------------
local spawnPad = Instance.new("SpawnLocation")
spawnPad.Anchored = true
spawnPad.Size = Vector3.new(14, 1, 14)
spawnPad.Position = START
spawnPad.Color = COLORS.check
spawnPad.Material = Enum.Material.Neon
spawnPad.Duration = 0
spawnPad.Parent = map
checkpoints[0] = CFrame.new(START)

local welcome = part({ Size = Vector3.new(20, 6, 1), Position = START + Vector3.new(0, 7, -7), Color = COLORS.wood, Material = Enum.Material.WoodPlanks })
label(welcome, "🐺 Бакс загубив кісточки! Допоможи знайти! 🦴", Enum.NormalId.Back, Color3.new(1, 1, 1))
label(welcome, "🐺 Бакс загубив кісточки! Допоможи знайти! 🦴", Enum.NormalId.Front, Color3.new(1, 1, 1))

cursor = START
checkpoint(START + Vector3.new(0, 0.6, 0)) -- 1

jumpSection(5)
cursor = cursor + Vector3.new(0, 0, 12); checkpoint(cursor) -- 2
quizSection()
lavaSection(50)
checkpoint(cursor) -- 3
movingSection(4)
checkpoint(cursor) -- 4
quizSection()
vanishSection(7)
cursor = cursor + Vector3.new(0, 0, 11); checkpoint(cursor) -- 5
spinnerSection()
cursor = cursor + Vector3.new(0, 0, 12); checkpoint(cursor) -- 6
quizSection()
jumpSection(6)
cursor = cursor + Vector3.new(0, 0, 12); checkpoint(cursor) -- 7
lavaSection(60)
checkpoint(cursor) -- 8
quizSection()
movingSection(5)
vanishSection(6)
cursor = cursor + Vector3.new(0, 0, 11); checkpoint(cursor) -- 9
quizSection()
spinnerSection()
finish()

-- Хто впав у прірву — назад на чекпоінт
local floor = part({ Size = Vector3.new(400, 1, 2000), Position = Vector3.new(0, START.Y - 25, 800), Transparency = 1, CanCollide = false })
makeKill(floor)

print("🐺 Baks' Bone Run збудовано! Етапів: " .. stageCount)
