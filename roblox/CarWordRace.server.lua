--[[
	🏎️ CAR WORD RACE — Перегони слів 🏁
	-----------------------------------------------
	Оригінальна гра-перегони для Roblox.
	Кожен гравець з'являється у власній машині й мчить трасою:
	збирає монетки, збиває конуси, стрибає з трамплінів над лавою,
	ухиляється від червоних молотів і проїжджає "англійські ворота":
	треба в'їхати у ворота з правильним англійським словом,
	інакше — БАХ! — і назад на чекпоінт.

	КЕРУВАННЯ:  W / S — газ і задній хід,  A / D — повороти.
	            Пробіл — вийти з машини (сісти назад — підійти до сидіння).
	            Якщо застряг — меню Roblox → Reset Character.

	ЯК ЗАПУСТИТИ:
	1. Відкрий Roblox Studio → New → Baseplate.
	2. У вікні Explorer натисни "+" біля ServerScriptService → Script.
	3. Видали все, що там написано, і встав цей файл повністю.
	4. Натисни Play (F5). Траса й машини з'являться самі.
--]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

Players.RespawnTime = 1.5

------------------------------------------------------------
-- НАЛАШТУВАННЯ
------------------------------------------------------------
local START = Vector3.new(0, 60, 0) -- старт (верх дороги), траса йде вперед по -Z
local MAX_SPEED = 70 -- максимальна швидкість
local REVERSE_SPEED = 25 -- задній хід
local ACCEL = 45 -- розгін
local BRAKE = 90 -- гальмування
local TURN_RATE = 2.4 -- швидкість повороту
local BOOST_SPEED = 115 -- швидкість на прискорювачі

-- Англійські ворота: питання, правильна відповідь і дві хибні
local QUIZ = {
	{ q = "Як англійською «машина»?", right = "CAR", wrong = { "CAT", "CUP" } },
	{ q = "Як англійською «колесо»?", right = "WHEEL", wrong = { "WHALE", "WALL" } },
	{ q = "Як англійською «дорога»?", right = "ROAD", wrong = { "ROSE", "READ" } },
	{ q = "Як англійською «швидко»?", right = "FAST", wrong = { "SLOW", "LAST" } },
	{ q = "Як англійською «стоп»?", right = "STOP", wrong = { "SHOP", "STAR" } },
	{ q = "Як англійською «ліворуч»?", right = "LEFT", wrong = { "RIGHT", "LIFT" } },
}

local COLORS = {
	road = Color3.fromRGB(55, 58, 66),
	line = Color3.fromRGB(255, 255, 255),
	curb = Color3.fromRGB(230, 50, 50),
	lava = Color3.fromRGB(255, 70, 30),
	check = Color3.fromRGB(80, 220, 120),
	coin = Color3.fromRGB(255, 205, 40),
	gate = Color3.fromRGB(80, 170, 255),
	boost = Color3.fromRGB(0, 255, 200),
}

local CAR_COLORS = {
	Color3.fromRGB(230, 40, 40), Color3.fromRGB(30, 120, 255), Color3.fromRGB(255, 200, 0),
	Color3.fromRGB(40, 200, 90), Color3.fromRGB(255, 120, 0), Color3.fromRGB(170, 70, 255),
	Color3.fromRGB(255, 90, 180), Color3.fromRGB(240, 240, 240),
}

------------------------------------------------------------
-- ДОПОМІЖНІ ФУНКЦІЇ
------------------------------------------------------------
local map = Instance.new("Folder")
map.Name = "CarWordRace"
map.Parent = workspace

local carsFolder = Instance.new("Folder")
carsFolder.Name = "Cars"
carsFolder.Parent = workspace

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

local function label(parentPart, text, face, color)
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
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.Parent = gui
	return t
end

-- Напис з обох боків (щоб було видно хоч звідки під'їжджаєш)
local function label2(p, text, color)
	label(p, text, Enum.NormalId.Front, color)
	label(p, text, Enum.NormalId.Back, color)
end

local function billboard(adornee, text, color, offset)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(240, 50)
	b.StudsOffset = offset or Vector3.new(0, 4, 0)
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

local function boom(position)
	local e = Instance.new("Explosion")
	e.Position = position
	e.BlastPressure = 0 -- без поштовху, лише красивий "бах"
	e.DestroyJointRadiusPercent = 0
	e.Parent = workspace
end

------------------------------------------------------------
-- ГРАВЦІ, МАШИНИ, ЧЕКПОІНТИ
------------------------------------------------------------
local checkpoints = {} -- [номер] = CFrame, де з'являється машина
local playerStage = {} -- [player] = номер чекпоінта
local cars = {} -- [player] = { model, seat, chassis, lv, av, speed, boostUntil }

-- Хто торкнувся: гравець і (якщо це машина) модель машини
local function resolveHit(hit)
	local m = hit and hit:FindFirstAncestorWhichIsA("Model")
	while m do
		local pl = Players:GetPlayerFromCharacter(m)
		if pl then return pl, nil end
		local ownerId = m:GetAttribute("OwnerId")
		if ownerId then return Players:GetPlayerByUserId(ownerId), m end
		m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return nil, nil
end

local function addCoins(player, amount)
	local stats = player and player:FindFirstChild("leaderstats")
	local c = stats and stats:FindFirstChild("Coins")
	if c then c.Value = c.Value + amount end
end

local function destroyCar(player)
	local c = cars[player]
	if c then
		cars[player] = nil
		if c.model then c.model:Destroy() end
	end
end

local function killPlayer(player)
	local char = player and player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum.Health = 0 end
end

-- Будуємо машину. Невидима "коробка" знизу — це фізика, все інше — краса.
local function buildCar(player, cf)
	local model = Instance.new("Model")
	model.Name = player.Name .. "_Car"
	model:SetAttribute("OwnerId", player.UserId)

	local paint = CAR_COLORS[math.random(1, #CAR_COLORS)]

	local chassis = part({
		Name = "Chassis",
		Anchored = false,
		Size = Vector3.new(7, 3, 11),
		CFrame = cf,
		Transparency = 1,
		CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.05, 0, 100, 1),
		Parent = model,
	})

	local function deco(size, offset, color, material, shape)
		local p = part({
			Anchored = false,
			CanCollide = false,
			Massless = true,
			Size = size,
			CFrame = cf * offset,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			Parent = model,
		})
		if shape then p.Shape = shape end
		local w = Instance.new("WeldConstraint")
		w.Part0 = chassis
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- кузов
	deco(Vector3.new(7, 1.6, 11), CFrame.new(0, 0.3, 0), paint, Enum.Material.SmoothPlastic)
	deco(Vector3.new(6.6, 0.8, 4), CFrame.new(0, 1.4, -3.4), paint) -- капот
	deco(Vector3.new(6.4, 1.6, 0.3), CFrame.new(0, 2.2, -1.3) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(170, 220, 255), Enum.Material.Glass) -- лобове скло
	deco(Vector3.new(7.4, 0.3, 1.4), CFrame.new(0, 2.6, 5), Color3.fromRGB(30, 30, 30)) -- спойлер
	deco(Vector3.new(0.3, 1.2, 0.3), CFrame.new(-2.6, 1.8, 5), Color3.fromRGB(30, 30, 30))
	deco(Vector3.new(0.3, 1.2, 0.3), CFrame.new(2.6, 1.8, 5), Color3.fromRGB(30, 30, 30))
	-- фари й стопи
	for _, x in ipairs({ -2.5, 2.5 }) do
		deco(Vector3.new(1.4, 0.6, 0.2), CFrame.new(x, 0.6, -5.55), Color3.fromRGB(255, 255, 200), Enum.Material.Neon)
		deco(Vector3.new(1.4, 0.5, 0.2), CFrame.new(x, 0.6, 5.55), Color3.fromRGB(255, 30, 30), Enum.Material.Neon)
	end
	-- колеса (лише для краси, їздить "коробка")
	for _, x in ipairs({ -3.4, 3.4 }) do
		for _, z in ipairs({ -3.6, 3.6 }) do
			deco(Vector3.new(1.2, 2.6, 2.6), CFrame.new(x, -0.2, z), Color3.fromRGB(25, 25, 25), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			deco(Vector3.new(1.3, 1.2, 1.2), CFrame.new(x, -0.2, z), Color3.fromRGB(200, 200, 210), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end

	-- сидіння водія
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.CFrame = cf * CFrame.new(0, 1.6, 1.5)
	seat.Color = Color3.fromRGB(30, 30, 30)
	seat.Massless = true
	seat.CanCollide = false
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.MaxSpeed = 0
	seat.Parent = model
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = chassis
	sw.Part1 = seat
	sw.Parent = seat

	-- двигун: тягне вперед по землі, гравітація працює як завжди
	local att = Instance.new("Attachment")
	att.Parent = chassis
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.PlaneVelocity = Vector2.new(0, 0)
	lv.MaxForce = 80000
	lv.Parent = chassis

	-- кермо: крутить машину і не дає їй перевернутись
	local av = Instance.new("AngularVelocity")
	av.Attachment0 = att
	av.RelativeTo = Enum.ActuatorRelativeTo.World
	av.AngularVelocity = Vector3.new(0, 0, 0)
	av.MaxTorque = 200000
	av.Parent = chassis

	billboard(chassis, player.DisplayName, Color3.new(1, 1, 1), Vector3.new(0, 5, 0))

	model.PrimaryPart = chassis
	model.Parent = carsFolder

	return { model = model, seat = seat, chassis = chassis, lv = lv, av = av, speed = 0, boostUntil = 0 }
end

local function spawnCarFor(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return end

	destroyCar(player)
	local cf = checkpoints[playerStage[player] or 1] or CFrame.new(START + Vector3.new(0, 2, 0))
	-- кілька гравців на одному чекпоінті — ставимо машини поруч
	local slot = (player.UserId % 3) - 1
	cf = cf + Vector3.new(slot * 9, 0, 0)

	local car = buildCar(player, cf)
	cars[player] = car
	char:PivotTo(car.seat.CFrame + Vector3.new(0, 3, 0))
	task.wait(0.1)
	if hum.Health > 0 and car.model.Parent then
		car.seat:Sit(hum)
	end
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = 0
	coins.Parent = stats

	playerStage[player] = 1

	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 5)
		local root = char:WaitForChild("HumanoidRootPart", 5)
		if not hum or not root then return end
		hum.Died:Connect(function()
			local c = cars[player]
			if c and c.chassis then boom(c.chassis.Position) end
			task.delay(0.3, function() destroyCar(player) end)
		end)
		task.wait(0.2)
		spawnCarFor(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end
Players.PlayerRemoving:Connect(function(p)
	destroyCar(p)
	playerStage[p] = nil
end)

-- Головний цикл: газ, гальма, кермо
local function approach(value, target, step)
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	for player, c in pairs(cars) do
		if not c.model.Parent or not c.chassis.Parent then
			cars[player] = nil
		else
			local throttle, steer = 0, 0
			if c.seat.Occupant then
				throttle = c.seat.ThrottleFloat
				steer = c.seat.SteerFloat
			end

			local target
			if now < c.boostUntil then
				target = BOOST_SPEED
			elseif throttle > 0 then
				target = throttle * MAX_SPEED
			elseif throttle < 0 then
				target = throttle * REVERSE_SPEED
			else
				target = 0
			end

			local rate = BRAKE
			if target ~= 0 and (target > 0) == (c.speed >= 0) and math.abs(target) > math.abs(c.speed) then
				rate = ACCEL
			end
			if now < c.boostUntil then rate = 400 end
			c.speed = approach(c.speed, target, rate * dt)

			local look = c.chassis.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.01 then flat = flat.Unit end
			local v = flat * c.speed
			c.lv.PlaneVelocity = Vector2.new(v.X, v.Z)

			local turnFactor = math.clamp(c.speed / 25, -1, 1)
			c.av.AngularVelocity = Vector3.new(0, -steer * TURN_RATE * turnFactor, 0)
		end
	end
end)

-- Все, що вбиває: лава, молоти, неправильні ворота
local function makeKill(p)
	p.Touched:Connect(function(hit)
		local player, carModel = resolveHit(hit)
		if carModel then
			-- машина: "бах" для того, хто за кермом; порожню просто прибираємо
			local seat = carModel:FindFirstChild("DriverSeat")
			local hum = seat and seat.Occupant
			if hum then
				if hum.Health > 0 then hum.Health = 0 end
			else
				if player and cars[player] and cars[player].model == carModel then
					cars[player] = nil
				end
				carModel:Destroy()
			end
		elseif player then
			killPlayer(player)
		end
	end)
end

------------------------------------------------------------
-- ЕЛЕМЕНТИ ТРАСИ
------------------------------------------------------------
local cursor = START -- поточна точка (верх дороги), рухаємось по -Z
local stageCount = 0
local ROAD_W = 30

local coins = {}

local function coin(pos)
	local c = part({
		Name = "Coin",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 3, 3),
		CFrame = CFrame.new(pos),
		Color = COLORS.coin,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	table.insert(coins, { part = c, base = pos, t0 = math.random() * 6 })
	local taken = false
	c.Touched:Connect(function(hit)
		if taken then return end
		local player = resolveHit(hit)
		if not player then return end
		taken = true
		addCoins(player, 1)
		c.Transparency = 1
		task.delay(6, function()
			c.Transparency = 0
			taken = false
		end)
	end)
end

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for _, c in ipairs(coins) do
		c.part.CFrame = CFrame.new(c.base + Vector3.new(0, math.sin(t * 3 + c.t0) * 0.4, 0)) * CFrame.Angles(0, t * 2 + c.t0, 0)
	end
end)

-- Пряма дорога з бортиками і розміткою
local function road(len, opts)
	opts = opts or {}
	local w = opts.width or ROAD_W
	local center = cursor + Vector3.new(0, -1, -len / 2)
	part({ Size = Vector3.new(w, 2, len), Position = center, Color = COLORS.road, Material = Enum.Material.Asphalt })
	if not opts.noCurbs then
		for _, sx in ipairs({ -1, 1 }) do
			part({ Size = Vector3.new(1.5, 2.5, len), Position = cursor + Vector3.new(sx * (w / 2 + 0.75), 0.25, -len / 2), Color = COLORS.curb })
		end
	end
	-- пунктир посередині
	local z = 4
	while z < len - 2 do
		part({ Size = Vector3.new(0.6, 0.1, 4), Position = cursor + Vector3.new(0, 0.05, -z), Color = COLORS.line, CanCollide = false })
		z = z + 10
	end
	if opts.coins then
		local i = 0
		z = 12
		while z < len - 6 do
			i = i + 1
			local x = ((i % 3) - 1) * (w / 4)
			coin(cursor + Vector3.new(x, 2.5, -z))
			z = z + 12
		end
	end
	cursor = cursor + Vector3.new(0, 0, -len)
end

local function boostPad(pos)
	local pad = part({ Size = Vector3.new(10, 0.3, 8), Position = pos + Vector3.new(0, 0.1, 0), Color = COLORS.boost, Material = Enum.Material.Neon, CanCollide = false })
	local t = label(pad, "▲ BOOST ▲", Enum.NormalId.Top, Color3.fromRGB(0, 60, 60))
	t.Rotation = 180
	pad.Touched:Connect(function(hit)
		local player, carModel = resolveHit(hit)
		local c = player and cars[player]
		if c and carModel == c.model then
			c.boostUntil = os.clock() + 1.3
		end
	end)
end

local function checkpoint()
	stageCount = stageCount + 1
	local n = stageCount
	local start = cursor
	road(24)
	local mid = start + Vector3.new(0, 0, -12)
	for _, sx in ipairs({ -1, 1 }) do
		part({ Size = Vector3.new(2, 12, 2), Position = mid + Vector3.new(sx * (ROAD_W / 2 + 2), 6, 0), Color = COLORS.check, Material = Enum.Material.Neon })
	end
	local beam = part({ Size = Vector3.new(ROAD_W + 6, 3, 2), Position = mid + Vector3.new(0, 13, 0), Color = Color3.fromRGB(30, 30, 30) })
	label2(beam, "CHECKPOINT " .. n, COLORS.check)
	local trigger = part({ Size = Vector3.new(ROAD_W, 12, 3), Position = mid + Vector3.new(0, 6, 0), Transparency = 1, CanCollide = false })
	checkpoints[n] = CFrame.new(start + Vector3.new(0, 2, -6))

	trigger.Touched:Connect(function(hit)
		local player = resolveHit(hit)
		if not player then return end
		if (playerStage[player] or 1) < n then
			playerStage[player] = n
			local s = player.leaderstats:FindFirstChild("Stage")
			if s then s.Value = n end
			local fx = Instance.new("Sparkles")
			fx.Parent = beam
			Debris:AddItem(fx, 1.5)
		end
	end)
end

-- Конуси, які можна збивати (через 15 с повертаються на місце)
local function coneSection(len)
	local start = cursor
	road(len, { coins = true })
	local cones = {}
	local z = 20
	local i = 0
	while z < len - 10 do
		i = i + 1
		local x = (i % 2 == 0) and -6 or 6
		for k = -1, 1 do
			local cf = CFrame.new(start + Vector3.new(x + k * 3, 1.5, -z))
			local cone = part({
				Name = "Cone",
				Anchored = false,
				Size = Vector3.new(1.6, 3, 1.6),
				CFrame = cf,
				Color = Color3.fromRGB(255, 120, 0),
				CustomPhysicalProperties = PhysicalProperties.new(0.2, 0.5, 0.3),
			})
			local stripe = part({ Anchored = false, CanCollide = false, Massless = true, Size = Vector3.new(1.7, 0.5, 1.7), CFrame = cf, Color = Color3.new(1, 1, 1) })
			local w = Instance.new("WeldConstraint")
			w.Part0 = cone
			w.Part1 = stripe
			w.Parent = stripe
			table.insert(cones, { cone = cone, cf = cf })
		end
		z = z + 22
	end
	task.spawn(function()
		while true do
			task.wait(15)
			for _, c in ipairs(cones) do
				if c.cone.Parent then
					c.cone.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
					c.cone.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
					c.cone.CFrame = c.cf
				end
			end
		end
	end)
end

-- Трамплін над лавою
local function rampJump(gap)
	road(50, { coins = true })
	boostPad(cursor + Vector3.new(0, 0, 14))
	-- нахилена плита-трамплін
	local L, angle = 26, math.rad(14)
	local rampStart = cursor
	road(L)
	local cy = rampStart.Y - 0.5 * math.cos(angle) + (L / 2) * math.sin(angle)
	part({
		Size = Vector3.new(ROAD_W, 1, L),
		CFrame = CFrame.new(rampStart.X, cy, rampStart.Z - L / 2) * CFrame.Angles(angle, 0, 0),
		Color = Color3.fromRGB(255, 210, 0),
		Material = Enum.Material.DiamondPlate,
	})
	-- лава в ямі
	local lava = part({ Size = Vector3.new(ROAD_W + 40, 1, gap + 30), Position = cursor + Vector3.new(0, -14, -gap / 2), Color = COLORS.lava, Material = Enum.Material.Neon })
	makeKill(lava)
	for _ = 1, 3 do
		coin(cursor + Vector3.new(math.random(-8, 8), 10, -gap / 2))
	end
	cursor = cursor + Vector3.new(0, 0, -gap)
	road(30)
end

-- Англійські ворота: 3 смуги, правильне слово пропускає
local quizIndex = 0
local function quizSection()
	quizIndex = quizIndex % #QUIZ + 1
	local q = QUIZ[quizIndex]
	local W = 36
	local start = cursor
	road(80, { width = W })

	local gateZ = start.Z - 50
	local sign = part({ Size = Vector3.new(W, 6, 1), Position = Vector3.new(start.X, start.Y + 19, gateZ), Color = Color3.fromRGB(25, 25, 60) })
	label2(sign, q.q, Color3.fromRGB(255, 230, 120))
	part({ Size = Vector3.new(W + 4, 2, 2), Position = Vector3.new(start.X, start.Y + 15, gateZ), Color = Color3.fromRGB(30, 30, 30) })

	local answers = { { text = q.right, ok = true } }
	for _, w in ipairs(q.wrong) do table.insert(answers, { text = w, ok = false }) end
	for i = #answers, 2, -1 do
		local j = math.random(1, i)
		answers[i], answers[j] = answers[j], answers[i]
	end

	-- перегородки між смугами (щоб не можна було передумати в останню мить)
	for _, x in ipairs({ -W / 2, -W / 6, W / 6, W / 2 }) do
		part({ Size = Vector3.new(1.5, 15, 22), Position = Vector3.new(start.X + x, start.Y + 7.5, gateZ + 10), Color = COLORS.gate, Material = Enum.Material.Glass, Transparency = 0.3 })
	end

	for i, a in ipairs(answers) do
		local x = start.X + (i - 2) * (W / 3)
		local gate = part({
			Name = "Gate_" .. a.text,
			Size = Vector3.new(W / 3 - 1.5, 14, 1),
			Position = Vector3.new(x, start.Y + 7, gateZ),
			Color = COLORS.gate,
			Material = Enum.Material.ForceField,
			Transparency = 0.2,
			CanCollide = not a.ok,
		})
		label2(gate, a.text, Color3.new(1, 1, 1))
		local cooldown = {}
		gate.Touched:Connect(function(hit)
			local player = resolveHit(hit)
			if not player or cooldown[player] then return end
			cooldown[player] = true
			task.delay(2, function() cooldown[player] = nil end)
			if a.ok then
				addCoins(player, 5)
				local fx = Instance.new("Sparkles")
				fx.SparkleColor = Color3.fromRGB(80, 255, 120)
				fx.Parent = gate
				Debris:AddItem(fx, 1.5)
				local b = billboard(gate, "Correct! +5 🪙", Color3.fromRGB(80, 255, 120), Vector3.new(0, 9, 0))
				Debris:AddItem(b, 1.5)
			else
				gate.Color = Color3.fromRGB(255, 60, 60)
				task.delay(1, function() gate.Color = COLORS.gate end)
				killPlayer(player)
			end
		end)
	end
end

-- Вузький міст над лавою з червоними молотами
local function hammerBridge(len)
	local start = cursor
	road(len, { width = 14, noCurbs = true })
	local lava = part({ Size = Vector3.new(120, 1, len + 10), Position = start + Vector3.new(0, -16, -len / 2), Color = COLORS.lava, Material = Enum.Material.Neon })
	makeKill(lava)
	local z = 25
	local i = 0
	while z < len - 10 do
		i = i + 1
		local from = start + Vector3.new(-18, 3, -z)
		local to = start + Vector3.new(18, 3, -z)
		if i % 2 == 0 then from, to = to, from end
		local hammer = part({ Size = Vector3.new(6, 6, 6), Position = from, Color = Color3.fromRGB(220, 30, 30), Material = Enum.Material.Neon, CanCollide = false })
		makeKill(hammer)
		local info = TweenInfo.new(1.6 + (i % 3) * 0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(hammer, info, { Position = to }):Play()
		coin(start + Vector3.new(0, 2.5, -z + 10))
		z = z + 28
	end
end

-- Фініш: кубок, конфеті й кнопка "Ще раз!"
local function finish()
	local start = cursor
	road(20)
	local mid = start + Vector3.new(0, 0, -10)
	local beam = part({ Size = Vector3.new(ROAD_W + 6, 4, 2), Position = mid + Vector3.new(0, 13, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon })
	label2(beam, "🏁 FINISH 🏁", Color3.new(0, 0, 0))
	for _, sx in ipairs({ -1, 1 }) do
		part({ Size = Vector3.new(2, 12, 2), Position = mid + Vector3.new(sx * (ROAD_W / 2 + 2), 6, 0), Color = Color3.new(0, 0, 0) })
	end
	local trigger = part({ Size = Vector3.new(ROAD_W, 12, 3), Position = mid + Vector3.new(0, 6, 0), Transparency = 1, CanCollide = false })

	-- площа переможців
	local plaza = cursor + Vector3.new(0, 0, -40)
	part({ Size = Vector3.new(80, 2, 80), Position = plaza + Vector3.new(0, -1, 0), Color = Color3.fromRGB(255, 215, 90), Material = Enum.Material.Neon })
	for _, sx in ipairs({ -1, 1 }) do
		part({ Size = Vector3.new(2, 4, 80), Position = plaza + Vector3.new(sx * 41, 1, 0), Color = COLORS.curb })
	end
	part({ Size = Vector3.new(80, 4, 2), Position = plaza + Vector3.new(0, 1, -41), Color = COLORS.curb })
	local trophy = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 6, 6), CFrame = CFrame.new(plaza + Vector3.new(0, 6, -25)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Foil })
	billboard(trophy, "🏆 YOU WIN! 🏆", Color3.new(1, 1, 1), Vector3.new(0, 7, 0))

	local winners = {}
	trigger.Touched:Connect(function(hit)
		local player = resolveHit(hit)
		if not player or winners[player] then return end
		winners[player] = true
		addCoins(player, 50)
		for _ = 1, 50 do
			local c = Instance.new("Part")
			c.Size = Vector3.new(0.6, 0.1, 0.6)
			c.Color = Color3.fromHSV(math.random(), 0.8, 1)
			c.Material = Enum.Material.Neon
			c.CanCollide = false
			c.Position = mid + Vector3.new(math.random(-15, 15), 16, math.random(-4, 4))
			c.Parent = map
			Debris:AddItem(c, 4)
		end
		local msg = Instance.new("Message")
		msg.Text = "🏁 " .. player.DisplayName .. " фінішував! Great driving! 🏎️"
		msg.Parent = workspace
		Debris:AddItem(msg, 4)
	end)

	-- в'їдь на фіолетову плиту — почнеш спочатку
	local again = part({ Size = Vector3.new(14, 0.4, 10), Position = plaza + Vector3.new(25, 0.2, -10), Color = Color3.fromRGB(150, 90, 255), Material = Enum.Material.Neon, CanCollide = false })
	billboard(again, "↩ Ще раз!", Color3.fromRGB(220, 200, 255))
	again.Touched:Connect(function(hit)
		local player = resolveHit(hit)
		if not player or not winners[player] then return end
		winners[player] = nil
		playerStage[player] = 1
		local s = player.leaderstats:FindFirstChild("Stage")
		if s then s.Value = 1 end
		destroyCar(player)
		player:LoadCharacter()
	end)
end

------------------------------------------------------------
-- БУДУЄМО ТРАСУ
------------------------------------------------------------
-- стартовий майданчик
part({ Size = Vector3.new(70, 2, 50), Position = START + Vector3.new(0, -1, 20), Color = COLORS.road, Material = Enum.Material.Asphalt })
local spawnPad = Instance.new("SpawnLocation")
spawnPad.Anchored = true
spawnPad.Size = Vector3.new(10, 1, 10)
spawnPad.Position = START + Vector3.new(0, 0.5, 35)
spawnPad.Color = COLORS.check
spawnPad.Material = Enum.Material.Neon
spawnPad.Duration = 0
spawnPad.Parent = map

local welcome = part({ Size = Vector3.new(40, 8, 1), Position = START + Vector3.new(0, 16, -4), Color = Color3.fromRGB(25, 25, 60) })
label2(welcome, "🏎️ CAR WORD RACE! W/S — газ, A/D — кермо 🏁", Color3.fromRGB(255, 230, 120))

cursor = START
checkpoint() -- 1 (старт)
road(60, { coins = true })
coneSection(140)
checkpoint() -- 2
rampJump(16)
checkpoint() -- 3
quizSection()
checkpoint() -- 4
hammerBridge(150)
checkpoint() -- 5
quizSection()
rampJump(18)
checkpoint() -- 6
coneSection(100)
quizSection()
checkpoint() -- 7
hammerBridge(120)
rampJump(20)
checkpoint() -- 8
quizSection()
finish()

-- Хто вилетів з траси — назад на чекпоінт
local floor = part({ Size = Vector3.new(600, 1, 3000), Position = Vector3.new(0, START.Y - 35, -1300), Transparency = 1, CanCollide = false })
makeKill(floor)

print("🏎️ Car Word Race збудовано! Чекпоінтів: " .. stageCount)
