-- ZOOPTIQUE — Script serveur principal
-- Génère l'arène, fait apparaître les créatures, gère le tir, la capture,
-- la boutique, les revenus passifs du parc et la sauvegarde des joueurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")

local RNG = Random.new()

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local ShootEvent = Instance.new("RemoteEvent")
ShootEvent.Name = "Shoot"
ShootEvent.Parent = remotes

local SyncEvent = Instance.new("RemoteEvent")
SyncEvent.Name = "SyncState"
SyncEvent.Parent = remotes

local NotifyEvent = Instance.new("RemoteEvent")
NotifyEvent.Name = "Notify"
NotifyEvent.Parent = remotes

local ActionEvent = Instance.new("RemoteEvent")
ActionEvent.Name = "Action"
ActionEvent.Parent = remotes

local SPECIES = {
	{ name = "Lapin",   value = 5,   income = 1,  difficulty = 0.10,  ring = 1, size = 1.6, speed = 7,  color = Color3.fromRGB(226, 218, 208) },
	{ name = "Renard",  value = 14,  income = 2,  difficulty = 0.00,  ring = 2, size = 2.0, speed = 10, color = Color3.fromRGB(226, 129, 54) },
	{ name = "Cerf",    value = 30,  income = 4,  difficulty = -0.05, ring = 2, size = 2.6, speed = 9,  color = Color3.fromRGB(146, 102, 60) },
	{ name = "Loup",    value = 55,  income = 7,  difficulty = -0.10, ring = 3, size = 2.4, speed = 12, color = Color3.fromRGB(120, 124, 132) },
	{ name = "Aigle",   value = 95,  income = 12, difficulty = -0.15, ring = 4, size = 2.0, speed = 14, color = Color3.fromRGB(94, 84, 72) },
}

local VARIANTS = {
	{ name = "",            mult = 1,  chance = 0.85, scale = 1.0, color = nil,                        neon = false },
	{ name = "Doré",        mult = 5,  chance = 0.10, scale = 1.0, color = Color3.fromRGB(255, 200, 60), neon = false },
	{ name = "Géant",       mult = 3,  chance = 0.04, scale = 1.8, color = nil,                        neon = false },
	{ name = "Arc-en-ciel", mult = 15, chance = 0.01, scale = 1.2, color = nil,                        neon = true },
}

local RIFLES = {
	{ id = "bois",   name = "Fusil en Bois",   price = 0,    range = 200, zoom = 2, cooldown = 1.0 },
	{ id = "fer",    name = "Fusil en Fer",    price = 300,  range = 340, zoom = 4, cooldown = 0.8 },
	{ id = "or",     name = "Fusil en Or",     price = 1500, range = 520, zoom = 6, cooldown = 0.6 },
	{ id = "prisme", name = "Fusil Prisme",    price = 6000, range = 800, zoom = 8, cooldown = 0.45 },
}

local RIFLE_BY_ID = {}
for _, rifle in RIFLES do
	RIFLE_BY_ID[rifle.id] = rifle
end

local RING_CENTERS = {
	Vector3.new(0, 0, -160),
	Vector3.new(170, 0, -330),
	Vector3.new(-170, 0, -330),
	Vector3.new(90, 0, -560),
	Vector3.new(-90, 0, -560),
	Vector3.new(0, 0, -760),
}
local RING_RADIUS = 70

local XP_PER_LEVEL = 8
local MAX_ZOOM_LEVEL = 3
local MAX_WORLD_CREATURES = 14
local PARK_COLUMNS = 8
local PARK_SLOT_SPACING = 10
local PARK_ORIGIN = Vector3.new(70, 0, 40)
local SAVE_STORE_NAME = "ZooptiqueSave_v1"

local creaturesFolder = Instance.new("Folder")
creaturesFolder.Name = "Creatures"
creaturesFolder.Parent = workspace

local decorFolder = Instance.new("Folder")
decorFolder.Name = "Decor"
decorFolder.Parent = workspace

local parkFolder = Instance.new("Folder")
parkFolder.Name = "Parks"
parkFolder.Parent = workspace

local playerData = {}
local nextCreatureId = 1

local function pickVariant()
	local roll = RNG:NextNumber()
	local cumulative = 0
	for _, variant in VARIANTS do
		cumulative += variant.chance
		if roll <= cumulative then
			return variant
		end
	end
	return VARIANTS[1]
end

local function getRingCenter(ring)
	return RING_CENTERS[math.clamp(ring, 1, #RING_CENTERS)]
end

local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end

local function makeBillboard(parent, text, offsetY, textColor, textSize)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "InfoBillboard"
	billboard.Size = UDim2.new(0, 220, 0, 44)
	billboard.StudsOffset = Vector3.new(0, offsetY, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 800

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = textColor or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	if textSize then
		label.TextSize = textSize
	end
	label.Parent = billboard

	billboard.Parent = parent
	return billboard
end

local function buildPart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		part[key] = value
	end
	return part
end

local function buildArena()
	if not workspace:FindFirstChild("Sol") then
		local ground = buildPart({
			Name = "Sol",
			Size = Vector3.new(1200, 1, 1200),
			Position = Vector3.new(0, -0.5, 0),
			Color = Color3.fromRGB(96, 142, 70),
			Material = Enum.Material.Grass,
		})
		ground.Parent = workspace
	end

	if not workspace:FindFirstChildOfClass("SpawnLocation") then
		local spawnLocation = Instance.new("SpawnLocation")
		spawnLocation.Size = Vector3.new(14, 1, 14)
		spawnLocation.Position = Vector3.new(0, 0.5, 40)
		spawnLocation.Anchored = true
		spawnLocation.Neutral = true
		spawnLocation.Color = Color3.fromRGB(70, 70, 80)
		spawnLocation.Material = Enum.Material.Slate
		spawnLocation.TopSurface = Enum.SurfaceType.Smooth
		spawnLocation.Parent = workspace
	end

	local sign = buildPart({
		Name = "PanneauZooptique",
		Size = Vector3.new(16, 6, 1),
		Position = Vector3.new(0, 6, 30),
		Color = Color3.fromRGB(30, 30, 40),
	})
	sign.Parent = workspace
	makeBillboard(sign, "ZOOPTIQUE — Tire, capture, remplis ton parc !", 5, Color3.fromRGB(120, 230, 140), 24)

	local wallColor = Color3.fromRGB(60, 60, 70)
	local wallData = {
		{ pos = Vector3.new(0, 25, -600),   size = Vector3.new(1204, 50, 4) },
		{ pos = Vector3.new(0, 25, 600),    size = Vector3.new(1204, 50, 4) },
		{ pos = Vector3.new(-600, 25, 0),   size = Vector3.new(4, 50, 1204) },
		{ pos = Vector3.new(600, 25, 0),    size = Vector3.new(4, 50, 1204) },
	}
	for _, wall in wallData do
		local wallPart = buildPart({
			Name = "Mur",
			Size = wall.size,
			Position = wall.pos,
			Color = wallColor,
			Transparency = 1,
		})
		wallPart.Parent = workspace
	end

	for index, center in RING_CENTERS do
		local marker = buildPart({
			Name = "Zone" .. index,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, RING_RADIUS * 2, RING_RADIUS * 2),
			CFrame = CFrame.new(center + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(120, 230, 140),
			Material = Enum.Material.Neon,
			Transparency = 0.55,
			CanCollide = false,
		})
		marker.Parent = decorFolder
		makeBillboard(marker, "Zone " .. index, 4, Color3.fromRGB(120, 230, 140), 20)
	end

	for i = 1, 46 do
		local angle = RNG:NextNumber() * math.pi * 2
		local distance = 120 + RNG:NextNumber() * 440
		local pos = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance - 320)
		if RNG:NextNumber() < 0.7 then
			local trunk = buildPart({
				Name = "Arbre",
				Size = Vector3.new(2, 8 + RNG:NextNumber() * 5, 2),
				Position = pos + Vector3.new(0, 4, 0),
				Color = Color3.fromRGB(102, 74, 46),
				Material = Enum.Material.Wood,
			})
			trunk.Parent = decorFolder
			local leaves = buildPart({
				Name = "Feuillage",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(7, 7, 7),
				Position = pos + Vector3.new(0, 10, 0),
				Color = Color3.fromRGB(58, 125, 55),
				Material = Enum.Material.Grass,
			})
			leaves.Parent = decorFolder
		else
			local rock = buildPart({
				Name = "Rocher",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(3, 3, 3),
				Position = pos + Vector3.new(0, 1, 0),
				Color = Color3.fromRGB(130, 130, 135),
				Material = Enum.Material.Slate,
			})
			rock.Parent = decorFolder
		end
	end

	local target = buildPart({
		Name = "CibleEntrainement",
		Size = Vector3.new(10, 10, 1),
		CFrame = CFrame.new(Vector3.new(-60, 5, -20)) * CFrame.Angles(0, math.rad(60), 0),
		Color = Color3.fromRGB(230, 70, 70),
		Material = Enum.Material.SmoothPlastic,
	})
	target:SetAttribute("PracticeTarget", true)
	target.Parent = workspace
	makeBillboard(target, "Cible d'entraînement — améliore ta lunette !", 7, Color3.fromRGB(255, 220, 120), 20)

	local stand = buildPart({
		Name = "PiedCible",
		Size = Vector3.new(1, 5, 1),
		Position = Vector3.new(-60, 2.5, -20),
		Color = Color3.fromRGB(90, 90, 90),
	})
	stand.Parent = workspace
end

local function buildCreatureModel(species, variant, position, id)
	local model = Instance.new("Model")
	model.Name = species.name .. " #" .. id

	local color = variant.color or species.color
	local neon = variant.neon
	local s = species.size * variant.scale

	local body = buildPart({
		Name = "Body",
		Size = Vector3.new(s, s * 0.6, s * 1.5),
		CFrame = CFrame.new(position + Vector3.new(0, s * 0.45, 0)),
		Color = color,
		Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	body.Parent = model
	model.PrimaryPart = body

	local head = buildPart({
		Name = "Head",
		Size = Vector3.new(s * 0.55, s * 0.55, s * 0.55),
		CFrame = body.CFrame * CFrame.new(0, s * 0.3, -s * 0.85),
		Color = color,
		Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	head.Parent = model

	if species.name ~= "Lapin" then
		local earLeft = buildPart({
			Name = "EarLeft",
			Size = Vector3.new(s * 0.14, s * 0.35, s * 0.1),
			CFrame = head.CFrame * CFrame.new(-s * 0.18, s * 0.42, 0),
			Color = color,
			CanCollide = false,
		})
		earLeft.Parent = model

		local earRight = earLeft:Clone()
		earRight.Name = "EarRight"
		earRight.CFrame = head.CFrame * CFrame.new(s * 0.18, s * 0.42, 0)
		earRight.Parent = model
	end

	local tail = buildPart({
		Name = "Tail",
		Size = Vector3.new(s * 0.2, s * 0.2, s * 0.5),
		CFrame = body.CFrame * CFrame.new(0, s * 0.15, s * 0.85),
		Color = color,
		CanCollide = false,
	})
	tail.Parent = model

	for i = 1, 4 do
		local legX = (i % 2 == 0) and 1 or -1
		local legZ = (i <= 2) and 1 or -1
		local leg = buildPart({
			Name = "Leg" .. i,
			Size = Vector3.new(s * 0.16, s * 0.5, s * 0.16),
			CFrame = body.CFrame * CFrame.new(legX * s * 0.35, -s * 0.45, legZ * s * 0.5),
			Color = color,
			CanCollide = false,
		})
		leg.Parent = model
	end

	local snout = buildPart({
		Name = "Snout",
		Size = Vector3.new(s * 0.25, s * 0.2, s * 0.3),
		CFrame = head.CFrame * CFrame.new(0, -s * 0.08, -s * 0.38),
		Color = Color3.fromRGB(70, 55, 45),
		CanCollide = false,
	})
	snout.Parent = model

	if species.name == "Cerf" then
		for _, side in { -1, 1 } do
			local antler = buildPart({
				Name = "Antler",
				Size = Vector3.new(s * 0.08, s * 0.5, s * 0.08),
				CFrame = head.CFrame * CFrame.new(side * s * 0.2, s * 0.55, 0) * CFrame.Angles(0, 0, math.rad(side * 25)),
				Color = Color3.fromRGB(160, 130, 90),
				CanCollide = false,
			})
			antler.Parent = model
			local antlerBranch = buildPart({
				Name = "AntlerBranch",
				Size = Vector3.new(s * 0.06, s * 0.3, s * 0.06),
				CFrame = antler.CFrame * CFrame.new(side * s * 0.1, s * 0.2, 0) * CFrame.Angles(0, 0, math.rad(side * 40)),
				Color = Color3.fromRGB(160, 130, 90),
				CanCollide = false,
			})
			antlerBranch.Parent = model
		end
	elseif species.name == "Aigle" then
		for _, side in { -1, 1 } do
			local wing = buildPart({
				Name = "Wing",
				Size = Vector3.new(s * 0.9, s * 0.08, s * 0.6),
				CFrame = body.CFrame * CFrame.new(side * s * 0.7, s * 0.15, 0) * CFrame.Angles(0, 0, math.rad(side * 12)),
				Color = Color3.fromRGB(70, 62, 54),
				CanCollide = false,
			})
			wing.Parent = model
		end
		local beak = buildPart({
			Name = "Beak",
			Size = Vector3.new(s * 0.14, s * 0.14, s * 0.3),
			CFrame = head.CFrame * CFrame.new(0, -s * 0.05, -s * 0.42),
			Color = Color3.fromRGB(240, 170, 50),
			CanCollide = false,
		})
		beak.Parent = model
	elseif species.name == "Lapin" then
		for _, side in { -1, 1 } do
			local bigEar = buildPart({
				Name = "BigEar",
				Size = Vector3.new(s * 0.14, s * 0.55, s * 0.08),
				CFrame = head.CFrame * CFrame.new(side * s * 0.16, s * 0.5, 0) * CFrame.Angles(math.rad(-8), 0, math.rad(side * 10)),
				Color = color,
				CanCollide = false,
			})
			bigEar.Parent = model
		end
	end

	local eyeLeft = buildPart({
		Name = "EyeLeft",
		Size = Vector3.new(s * 0.08, s * 0.08, s * 0.08),
		CFrame = head.CFrame * CFrame.new(-s * 0.15, s * 0.05, -s * 0.3),
		Color = Color3.fromRGB(20, 20, 20),
		CanCollide = false,
	})
	eyeLeft.Parent = model

	local eyeRight = eyeLeft:Clone()
	eyeRight.Name = "EyeRight"
	eyeRight.CFrame = head.CFrame * CFrame.new(s * 0.15, s * 0.05, -s * 0.3)
	eyeRight.Parent = model

	local displayName = species.name
	if variant.name ~= "" then
		displayName = species.name .. " " .. variant.name
	end
	local income = math.floor(species.income * variant.mult + 0.5)
	makeBillboard(body, displayName .. " • " .. income .. " pièces/min", 3, Color3.fromRGB(255, 255, 255), 18)

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part:SetAttribute("CreatureId", id)
		end
	end

	model:SetAttribute("CreatureId", id)
	model:SetAttribute("SpeciesIndex", table.find(SPECIES, species))
	model:SetAttribute("VariantIndex", table.find(VARIANTS, variant))
	model:SetAttribute("Income", income)
	model:SetAttribute("HomePos", position)

	return model
end

local function chooseWaypoint(model, position, now)
	local fleeUntil = model:GetAttribute("FleeUntil") or 0
	if now < fleeUntil then
		local away = (position - Vector3.new(0, 0, 40))
		away = Vector3.new(away.X, 0, away.Z)
		if away.Magnitude < 1 then
			away = Vector3.new(1, 0, 0)
		end
		return position + away.Unit * 60 + Vector3.new(RNG:NextNumber(-15, 15), 0, RNG:NextNumber(-15, 15)), true
	end
	local home = model:GetAttribute("HomePos") or position
	local offsetX = RNG:NextNumber(-RING_RADIUS * 0.8, RING_RADIUS * 0.8)
	local offsetZ = RNG:NextNumber(-RING_RADIUS * 0.8, RING_RADIUS * 0.8)
	return home + Vector3.new(offsetX, 0, offsetZ), false
end

local function moveCreature(model, now, dt)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local position = root.Position
	local waypoint = model:GetAttribute("Waypoint")
	local waypointUntil = model:GetAttribute("WaypointUntil") or 0

	if not waypoint or now > waypointUntil or (Vector3.new(waypoint.X, 0, waypoint.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < 2 then
		local newWaypoint, fleeing = chooseWaypoint(model, position, now)
		model:SetAttribute("Waypoint", newWaypoint)
		model:SetAttribute("Fleeing", fleeing)
		model:SetAttribute("WaypointUntil", now + RNG:NextNumber(3, 7))
		waypoint = newWaypoint
	end

	local speciesIndex = model:GetAttribute("SpeciesIndex") or 1
	local species = SPECIES[speciesIndex]
	if not species then
		return
	end
	local speed = species.speed
	if model:GetAttribute("Fleeing") then
		speed = speed * 3.5
	end

	local flat = Vector3.new(waypoint.X - position.X, 0, waypoint.Z - position.Z)
	if flat.Magnitude > 0.05 then
		local step = flat.Unit * math.min(speed * dt, flat.Magnitude)
		local newPos = position + step
		root.CFrame = CFrame.lookAt(newPos, Vector3.new(newPos.X + flat.Unit.X, newPos.Y, newPos.Z + flat.Unit.Z))
	end
end

task.spawn(function()
	while true do
		local dt = task.wait(0.15)
		local now = os.clock()
		for _, model in creaturesFolder:GetChildren() do
			local ok, err = pcall(moveCreature, model, now, dt)
			if not ok then
				warn("[ZOOPTIQUE] Erreur de déplacement : " .. tostring(err))
			end
		end
	end
end)

local function spawnCreature(speciesIndex)
	local species = SPECIES[speciesIndex]
	if not species then
		return
	end
	if #creaturesFolder:GetChildren() >= MAX_WORLD_CREATURES then
		return
	end

	local variant = pickVariant()
	local center = getRingCenter(species.ring)
	local position = center + Vector3.new(
		RNG:NextNumber(-RING_RADIUS * 0.7, RING_RADIUS * 0.7),
		0,
		RNG:NextNumber(-RING_RADIUS * 0.7, RING_RADIUS * 0.7)
	)

	local id = nextCreatureId
	nextCreatureId += 1

	local model = buildCreatureModel(species, variant, position, id)
	model:SetAttribute("Waypoint", position)
	model:SetAttribute("WaypointUntil", 0)
	model.Parent = creaturesFolder
end

local function initialSpawn()
	for index in SPECIES do
		spawnCreature(index)
		spawnCreature(index)
	end
	spawnCreature(4)
	spawnCreature(5)
end

local function buildParkStatue(player, speciesIndex, variantIndex, slot)
	local species = SPECIES[speciesIndex]
	local variant = VARIANTS[variantIndex]
	if not species or not variant then
		return
	end

	local playerFolder = parkFolder:FindFirstChild(tostring(player.UserId))
	if not playerFolder then
		playerFolder = Instance.new("Folder")
		playerFolder.Name = tostring(player.UserId)
		playerFolder:SetAttribute("PlayerName", player.Name)
		playerFolder.Parent = parkFolder
	end

	local column = slot % PARK_COLUMNS
	local row = math.floor(slot / PARK_COLUMNS)
	local basePosition = PARK_ORIGIN + Vector3.new(column * PARK_SLOT_SPACING, 0, row * PARK_SLOT_SPACING)

	local pedestal = buildPart({
		Name = "Socle",
		Size = Vector3.new(4, 1, 4),
		Position = basePosition + Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(200, 200, 210),
		Material = Enum.Material.Marble,
	})
	pedestal.Parent = playerFolder

	local statueColor = variant.color or (species and species.color) or Color3.fromRGB(200, 200, 200)
	local statue = buildPart({
		Name = "Statue",
		Size = Vector3.new(2.2, 2.2, 2.2),
		CFrame = CFrame.new(basePosition + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, math.rad(35), 0),
		Color = statueColor,
		Material = variant.neon and Enum.Material.Neon or Enum.Material.Marble,
	})
	statue.Parent = playerFolder

	local displayName = species and species.name or "Créature"
	if variant.name ~= "" then
		displayName = displayName .. " " .. variant.name
	end
	makeBillboard(statue, displayName, 3, Color3.fromRGB(255, 255, 255), 16)
end

local function countParkStatues(player)
	local playerFolder = parkFolder:FindFirstChild(tostring(player.UserId))
	if not playerFolder then
		return 0
	end
	local count = 0
	for _, child in playerFolder:GetChildren() do
		if child.Name == "Statue" then
			count += 1
		end
	end
	return count
end

local function computeIncome(data)
	local total = 0
	for _, entry in data.park do
		total += entry.income
	end
	return total
end

local function syncPlayer(player)
	local data = playerData[player]
	if not data then
		return
	end

	local rifle = RIFLE_BY_ID[data.equipped] or RIFLES[1]
	local income = computeIncome(data)

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local coinsStat = leaderstats:FindFirstChild("Pièces")
		if coinsStat then
			coinsStat.Value = math.floor(data.coins)
		end
		local animauxStat = leaderstats:FindFirstChild("Animaux")
		if animauxStat then
			animauxStat.Value = #data.park
		end
	end

	SyncEvent:FireClient(player, {
		coins = math.floor(data.coins),
		income = income,
		animaux = #data.park,
		rifleId = rifle.id,
		rifleName = rifle.name,
		rifleRange = rifle.range,
		rifleZoom = rifle.zoom,
		rifles = data.rifles,
		zoomLevel = data.zoomLevel,
		rangeXP = data.rangeXP,
		rangeXpNext = XP_PER_LEVEL,
		zoomFov = math.clamp(70 / (rifle.zoom + data.zoomLevel * 0.5), 8, 70),
	})
end

local function addCoins(player, data, amount)
	data.coins += amount
end

local function findCreatureById(id)
	for _, model in creaturesFolder:GetChildren() do
		if model:GetAttribute("CreatureId") == id then
			return model
		end
	end
	return nil
end

local function handleCapture(player, data, creatureModel, distance, rifle)
	local speciesIndex = creatureModel:GetAttribute("SpeciesIndex")
	local variantIndex = creatureModel:GetAttribute("VariantIndex")
	local species = SPECIES[speciesIndex]
	local variant = VARIANTS[variantIndex]
	if not species or not variant then
		return
	end

	local effectiveRange = rifle.range * (1 + 0.1 * data.zoomLevel)
	local distFactor = math.clamp(distance / effectiveRange, 0, 1)
	local chance = 0.95 - 0.7 * distFactor + species.difficulty
	if variant.scale > 1.2 then
		chance += 0.1
	end
	chance = math.clamp(chance, 0.1, 0.95)

	if RNG:NextNumber() > chance then
		creatureModel:SetAttribute("FleeUntil", os.clock() + 4)
		creatureModel:SetAttribute("WaypointUntil", 0)
		local name = species.name
		if variant.name ~= "" then
			name = species.name .. " " .. variant.name
		end
		notify(player, "💨 " .. name .. " s'est enfui ! Tire de plus près ou améliore ta portée.")
		return
	end

	local value = math.floor(species.value * variant.mult + 0.5)
	local income = math.floor(species.income * variant.mult + 0.5)
	local displayName = species.name
	if variant.name ~= "" then
		displayName = species.name .. " " .. variant.name
	end

	addCoins(player, data, value)
	table.insert(data.park, { species = speciesIndex, variant = variantIndex, income = income })
	buildParkStatue(player, speciesIndex, variantIndex, #data.park - 1)
	syncPlayer(player)

	local rarityTag = ""
	if variant.mult >= 5 then
		rarityTag = " ✨ RARE !"
	end
	notify(player, "✅ " .. displayName .. " capturé" .. rarityTag .. " ! +" .. value .. " pièces • +" .. income .. "/min")

	creatureModel:Destroy()
	local capturedSpecies = speciesIndex
	task.delay(6, function()
		spawnCreature(capturedSpecies)
	end)
end

local function handlePractice(player, data)
	addCoins(player, data, 2)
	data.rangeXP += 1
	if data.rangeXP >= XP_PER_LEVEL then
		data.rangeXP = 0
		if data.zoomLevel < MAX_ZOOM_LEVEL then
			data.zoomLevel += 1
			notify(player, "🎯 Lunette améliorée ! Niveau " .. data.zoomLevel .. " / " .. MAX_ZOOM_LEVEL)
		else
			notify(player, "🎯 Portée déjà au maximum. +2 pièces !")
		end
	end
	syncPlayer(player)
end

ShootEvent.OnServerEvent:Connect(function(player, origin, direction)
	local data = playerData[player]
	if not data then
		return
	end
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if origin ~= origin or direction ~= direction then
		return
	end

	local rifle = RIFLE_BY_ID[data.equipped] or RIFLES[1]
	local now = os.clock()
	if now - (data.lastShot or 0) < rifle.cooldown then
		return
	end
	data.lastShot = now

	local character = player.Character
	if not character or not character.PrimaryPart then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	if (head.Position - origin).Magnitude > 15 then
		return
	end

	local dir = direction
	if dir.Magnitude < 0.001 then
		return
	end
	dir = dir.Unit

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, decorFolder }

	local result = workspace:Raycast(origin, dir * 2000, params)
	if not result then
		return
	end

	local part = result.Instance
	if part:GetAttribute("PracticeTarget") then
		handlePractice(player, data)
		return
	end

	local creatureId = part:GetAttribute("CreatureId")
	if creatureId then
		local creatureModel = findCreatureById(creatureId)
		if creatureModel then
			handleCapture(player, data, creatureModel, (result.Position - origin).Magnitude, rifle)
		end
	end
end)

local function loadPlayerData(player)
	local data = {
		coins = 0,
		rifles = { "bois" },
		equipped = "bois",
		zoomLevel = 0,
		rangeXP = 0,
		park = {},
		lastShot = 0,
	}

	local store
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(SAVE_STORE_NAME)
	end)
	if ok and store then
		local saved
		local loadOk = pcall(function()
			saved = store:GetAsync("Player_" .. player.UserId)
		end)
		if loadOk and type(saved) == "table" then
			if type(saved.coins) == "number" then
				data.coins = saved.coins
			end
			if type(saved.rifles) == "table" then
				for _, id in saved.rifles do
					if RIFLE_BY_ID[id] and not table.find(data.rifles, id) then
						table.insert(data.rifles, id)
					end
				end
			end
			if RIFLE_BY_ID[saved.equipped] and table.find(data.rifles, saved.equipped) then
				data.equipped = saved.equipped
			end
			if type(saved.zoomLevel) == "number" then
				data.zoomLevel = math.clamp(math.floor(saved.zoomLevel), 0, MAX_ZOOM_LEVEL)
			end
			if type(saved.park) == "table" then
				for _, entry in saved.park do
					if type(entry) == "table" and type(entry.species) == "number" and type(entry.variant) == "number" then
						local species = SPECIES[entry.species]
						local variant = VARIANTS[entry.variant]
						if species and variant then
							table.insert(data.park, {
								species = entry.species,
								variant = entry.variant,
								income = math.floor(species.income * variant.mult + 0.5),
							})
						end
					end
				end
			end
		end
	else
		warn("[ZOOPTIQUE] DataStore indisponible (publie le jeu pour la sauvegarde) : " .. tostring(err))
	end

	return data
end

local function savePlayerData(player)
	local data = playerData[player]
	if not data then
		return
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(SAVE_STORE_NAME)
	end)
	if not ok or not store then
		return
	end
	local payload = {
		coins = math.floor(data.coins),
		rifles = data.rifles,
		equipped = data.equipped,
		zoomLevel = data.zoomLevel,
		park = data.park,
	}
	pcall(function()
		store:SetAsync("Player_" .. player.UserId, payload)
	end)
end

Players.PlayerAdded:Connect(function(player)
	local data = loadPlayerData(player)
	playerData[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local coinsStat = Instance.new("IntValue")
	coinsStat.Name = "Pièces"
	coinsStat.Parent = leaderstats

	local animauxStat = Instance.new("IntValue")
	animauxStat.Name = "Animaux"
	animauxStat.Parent = leaderstats

	leaderstats.Parent = player

	for index, entry in data.park do
		buildParkStatue(player, entry.species, entry.variant, index - 1)
	end

	player.CharacterAdded:Connect(function()
		task.wait(1)
		syncPlayer(player)
		notify(player, "🦁 Bienvenue au ZOOPTIQUE ! Clic gauche : tirer • Clic droit : lunette • B : boutique")
	end)

	syncPlayer(player)
end)

Players.PlayerRemoving:Connect(function(player)
	savePlayerData(player)
	playerData[player] = nil
	local playerFolder = parkFolder:FindFirstChild(tostring(player.UserId))
	if playerFolder then
		playerFolder:Destroy()
	end
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		savePlayerData(player)
	end
	task.wait(1)
end)

ActionEvent.OnServerEvent:Connect(function(player, action, value)
	local data = playerData[player]
	if not data or type(action) ~= "string" then
		return
	end

	if action == "buy" and type(value) == "string" then
		local rifle = RIFLE_BY_ID[value]
		if not rifle then
			return
		end
		if table.find(data.rifles, value) then
			notify(player, "Tu possèdes déjà ce fusil.")
			return
		end
		if data.coins < rifle.price then
			notify(player, "❌ Il te manque " .. (rifle.price - math.floor(data.coins)) .. " pièces pour le " .. rifle.name .. ".")
			return
		end
		addCoins(player, data, -rifle.price)
		table.insert(data.rifles, value)
		notify(player, "🎉 " .. rifle.name .. " acheté ! Ouvre la boutique pour l'équiper.")
		syncPlayer(player)
	elseif action == "equip" and type(value) == "string" then
		if table.find(data.rifles, value) then
			data.equipped = value
			local rifle = RIFLE_BY_ID[value]
			notify(player, "🔫 " .. rifle.name .. " équipé.")
			syncPlayer(player)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(30)
		for _, player in Players:GetPlayers() do
			local data = playerData[player]
			if data then
				local income = computeIncome(data)
				if income > 0 then
					addCoins(player, data, income / 2)
					syncPlayer(player)
				end
			end
		end
	end
end)

buildArena()
Lighting.ClockTime = 14.5
Lighting.Brightness = 2.2
Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 145)
initialSpawn()
