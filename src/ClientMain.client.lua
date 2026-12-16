-- ZOOPTIQUE — Script client principal
-- HUD, tir en vue première personne, lunette (zoom), boutique et notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shootEvent = remotes:WaitForChild("Shoot")
local syncEvent = remotes:WaitForChild("SyncState")
local notifyEvent = remotes:WaitForChild("Notify")
local actionEvent = remotes:WaitForChild("Action")

local RIFLES = {
	{ id = "bois",   name = "Fusil en Bois", price = 0,    range = 200, zoom = 2, cooldown = 1.0 },
	{ id = "fer",    name = "Fusil en Fer",  price = 300,  range = 340, zoom = 4, cooldown = 0.8 },
	{ id = "or",     name = "Fusil en Or",   price = 1500, range = 520, zoom = 6, cooldown = 0.6 },
	{ id = "prisme", name = "Fusil Prisme",  price = 6000, range = 800, zoom = 8, cooldown = 0.45 },
}

local state = {
	coins = 0,
	income = 0,
	animaux = 0,
	rifleId = "bois",
	rifleName = "Fusil en Bois",
	rifleRange = 200,
	rifleZoom = 2,
	rifles = { "bois" },
	zoomLevel = 0,
	rangeXP = 0,
	rangeXpNext = 8,
	zoomFov = 35,
}

local scoped = false
local lastShot = 0
local shopOpen = false

local playSound do
	function playSound(soundName, playbackSpeed, volume)
		local sound = Instance.new("Sound")
		sound.SoundId = "rbxasset://sounds/" .. soundName
		sound.PlaybackSpeed = playbackSpeed or 1
		sound.Volume = volume or 0.5
		sound.Parent = camera
		sound:Play()
		Debris:AddItem(sound, 3)
	end
end

local viewmodelParts = {}
local barrelPart

local function buildViewmodel()
	local model = Instance.new("Model")
	model.Name = "RifleViewmodel"

	local function addPart(name, size, color, material, offset)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = material
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		viewmodelParts[part] = offset
		part.Parent = model
		return part
	end

	addPart("Crosse", Vector3.new(0.22, 0.3, 1.1), Color3.fromRGB(112, 76, 46), Enum.Material.Wood, Vector3.new(0, -0.05, 0.95))
	addPart("Corps", Vector3.new(0.16, 0.16, 1.5), Color3.fromRGB(45, 45, 52), Enum.Material.Metal, Vector3.new(0, 0, 0.2))
	barrelPart = addPart("Canon", Vector3.new(0.09, 0.09, 1.1), Color3.fromRGB(30, 30, 34), Enum.Material.Metal, Vector3.new(0, 0.02, -0.85))
	addPart("Lunette", Vector3.new(0.12, 0.12, 0.5), Color3.fromRGB(20, 20, 24), Enum.Material.Metal, Vector3.new(0, 0.17, 0.1))
	addPart("Poignee", Vector3.new(0.12, 0.35, 0.16), Color3.fromRGB(60, 42, 26), Enum.Material.Wood, Vector3.new(0, -0.2, 0.55))

	model.Parent = camera
	return model
end

local viewmodel = buildViewmodel()

RunService.RenderStepped:Connect(function()
	local hipCFrame = scoped and CFrame.new(0, -0.11, -0.6) or CFrame.new(0.38, -0.32, -0.95)
	local base = camera.CFrame * hipCFrame
	for part, offset in viewmodelParts do
		part.CFrame = base * CFrame.new(offset)
	end
end)

local function drawMuzzleFlash()
	if not barrelPart then
		return
	end
	local muzzle = barrelPart.CFrame * CFrame.new(0, 0, -0.65)
	local flash = Instance.new("Part")
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 220, 120)
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(0.35, 0.35, 0.35)
	flash.CFrame = muzzle
	flash.Parent = camera

	local light = Instance.new("PointLight")
	light.Brightness = 3
	light.Range = 8
	light.Color = flash.Color
	light.Parent = flash

	local tween = TweenService:Create(flash, TweenInfo.new(0.12), { Transparency = 1, Size = Vector3.new(0.6, 0.6, 0.6) })
	tween:Play()
	Debris:AddItem(flash, 0.2)
end

local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ZooptiqueHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local function makeLabel(props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	for key, value in props do
		label[key] = value
	end
	return label
end

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 10)
topBar.Size = UDim2.new(0, 560, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
topBar.BackgroundTransparency = 0.35
topBar.BorderSizePixel = 0
topBar.Parent = screenGui

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 10)
topCorner.Parent = topBar

local coinsLabel = makeLabel({
	Name = "Coins",
	Position = UDim2.new(0, 10, 0, 0),
	Size = UDim2.new(0.34, 0, 1, 0),
	Text = "🪙 0",
	TextColor3 = Color3.fromRGB(255, 220, 120),
	TextXAlignment = Enum.TextXAlignment.Left,
})
coinsLabel.Parent = topBar

local incomeLabel = makeLabel({
	Name = "Income",
	Position = UDim2.new(0.36, 0, 0, 0),
	Size = UDim2.new(0.3, 0, 1, 0),
	Text = "+0/min",
	TextColor3 = Color3.fromRGB(140, 230, 150),
	TextXAlignment = Enum.TextXAlignment.Left,
})
incomeLabel.Parent = topBar

local animauxLabel = makeLabel({
	Name = "Animaux",
	Position = UDim2.new(0.67, 0, 0, 0),
	Size = UDim2.new(0.32, 0, 1, 0),
	Text = "🦁 0",
	TextXAlignment = Enum.TextXAlignment.Right,
})
animauxLabel.Parent = topBar

local rifleLabel = makeLabel({
	Name = "Rifle",
	Position = UDim2.new(0.5, 0, 0, 58),
	Size = UDim2.new(0, 320, 0, 22),
	Text = "🔫 Fusil en Bois",
	TextSize = 18,
})
rifleLabel.Parent = screenGui

local rangeLabel = makeLabel({
	Name = "Range",
	Position = UDim2.new(0.5, 0, 0, 80),
	Size = UDim2.new(0, 320, 0, 20),
	Text = "Lunette niveau 0/3",
	TextSize = 15,
	TextColor3 = Color3.fromRGB(200, 200, 210),
})
rangeLabel.Parent = screenGui

local hintLabel = makeLabel({
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.new(0, 700, 0, 24),
	Text = "Clic gauche : tirer  •  Clic droit (maintenu) : lunette  •  B : boutique",
	TextSize = 18,
	TextColor3 = Color3.fromRGB(230, 230, 240),
})
hintLabel.Parent = screenGui

local crosshair = Instance.new("Frame")
crosshair.Name = "Crosshair"
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.new(0.5, 0, 0.5, 0)
crosshair.Size = UDim2.fromOffset(6, 6)
crosshair.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
crosshair.BorderSizePixel = 0
crosshair.Parent = screenGui

local crosshairCorner = Instance.new("UICorner")
crosshairCorner.CornerRadius = UDim.new(1, 0)
crosshairCorner.Parent = crosshair

local function makeTick(rotation)
	local tick = Instance.new("Frame")
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Position = UDim2.new(0.5, 0, 0.5, 0)
	tick.Size = UDim2.fromOffset(2, 18)
	tick.Rotation = rotation
	tick.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	tick.BorderSizePixel = 0
	tick.Parent = crosshair
	return tick
end

makeTick(0)
makeTick(90)

local scopeFrame = Instance.new("Frame")
scopeFrame.Name = "Scope"
scopeFrame.Visible = false
scopeFrame.Size = UDim2.fromScale(1, 1)
scopeFrame.BackgroundTransparency = 1
scopeFrame.Parent = screenGui

local scopeSize = 420
local scopeHalf = scopeSize / 2

local function makeScopeRect(position, size)
	local rect = Instance.new("Frame")
	rect.Position = position
	rect.Size = size
	rect.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
	rect.BackgroundTransparency = 0.12
	rect.BorderSizePixel = 0
	rect.Parent = scopeFrame
	return rect
end

makeScopeRect(UDim2.new(0, 0, 0.5, -scopeHalf), UDim2.new(1, 0, 0.5, -scopeHalf))
makeScopeRect(UDim2.new(0, 0, 0.5, scopeHalf), UDim2.new(1, 0, 0.5, -scopeHalf))
makeScopeRect(UDim2.new(0.5, -scopeHalf, 0, 0), UDim2.new(0.5, -scopeHalf, 1, 0))
makeScopeRect(UDim2.new(0.5, scopeHalf, 0, 0), UDim2.new(0.5, -scopeHalf, 1, 0))

local scopeRing = Instance.new("Frame")
scopeRing.AnchorPoint = Vector2.new(0.5, 0.5)
scopeRing.Position = UDim2.fromScale(0.5, 0.5)
scopeRing.Size = UDim2.fromOffset(scopeSize, scopeSize)
scopeRing.BackgroundTransparency = 1
scopeRing.Parent = scopeFrame

local scopeRingCorner = Instance.new("UICorner")
scopeRingCorner.CornerRadius = UDim.new(1, 0)
scopeRingCorner.Parent = scopeRing

local scopeRingStroke = Instance.new("UIStroke")
scopeRingStroke.Thickness = 8
scopeRingStroke.Color = Color3.fromRGB(8, 8, 12)
scopeRingStroke.Transparency = 0.1
scopeRingStroke.Parent = scopeRing

local scopeLineV = Instance.new("Frame")
scopeLineV.AnchorPoint = Vector2.new(0.5, 0.5)
scopeLineV.Position = UDim2.fromScale(0.5, 0.5)
scopeLineV.Size = UDim2.new(0, 2, 1, 0)
scopeLineV.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
scopeLineV.BorderSizePixel = 0
scopeLineV.Parent = scopeRing

local scopeLineH = Instance.new("Frame")
scopeLineH.AnchorPoint = Vector2.new(0.5, 0.5)
scopeLineH.Position = UDim2.fromScale(0.5, 0.5)
scopeLineH.Size = UDim2.new(1, 0, 0, 2)
scopeLineH.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
scopeLineH.BorderSizePixel = 0
scopeLineH.Parent = scopeRing

local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "Notifications"
notifyContainer.AnchorPoint = Vector2.new(0.5, 0)
notifyContainer.Position = UDim2.new(0.5, 0, 0, 110)
notifyContainer.Size = UDim2.new(0, 620, 0, 220)
notifyContainer.BackgroundTransparency = 1
notifyContainer.Parent = screenGui

local notifyLayout = Instance.new("UIListLayout")
notifyLayout.FillDirection = Enum.FillDirection.Vertical
notifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
notifyLayout.Padding = UDim.new(0, 6)
notifyLayout.SortOrder = Enum.SortOrder.LayoutOrder
notifyLayout.Parent = notifyContainer

local shopButton = Instance.new("TextButton")
shopButton.Name = "ShopButton"
shopButton.AnchorPoint = Vector2.new(0, 1)
shopButton.Position = UDim2.new(0, 16, 1, -14)
shopButton.Size = UDim2.fromOffset(190, 44)
shopButton.BackgroundColor3 = Color3.fromRGB(40, 120, 70)
shopButton.Text = "🛒 Boutique (B)"
shopButton.Font = Enum.Font.GothamBold
shopButton.TextSize = 18
shopButton.TextColor3 = Color3.fromRGB(255, 255, 255)
shopButton.BorderSizePixel = 0
shopButton.Parent = screenGui

local shopButtonCorner = Instance.new("UICorner")
shopButtonCorner.CornerRadius = UDim.new(0, 10)
shopButtonCorner.Parent = shopButton

local shopFrame = Instance.new("Frame")
shopFrame.Name = "Shop"
shopFrame.AnchorPoint = Vector2.new(1, 0.5)
shopFrame.Position = UDim2.new(1, -16, 0.5, 0)
shopFrame.Size = UDim2.fromOffset(400, 330)
shopFrame.BackgroundColor3 = Color3.fromRGB(24, 24, 34)
shopFrame.BackgroundTransparency = 0.05
shopFrame.BorderSizePixel = 0
shopFrame.Visible = false
shopFrame.Modal = true
shopFrame.Parent = screenGui

local shopCorner = Instance.new("UICorner")
shopCorner.CornerRadius = UDim.new(0, 12)
shopCorner.Parent = shopFrame

local shopTitle = makeLabel({
	Name = "Title",
	Position = UDim2.new(0, 16, 0, 8),
	Size = UDim2.new(1, -32, 0, 30),
	Text = "🛒 Boutique — Fusils",
	TextSize = 22,
	TextColor3 = Color3.fromRGB(140, 230, 150),
	TextXAlignment = Enum.TextXAlignment.Left,
})
shopTitle.Parent = shopFrame

local shopCoins = makeLabel({
	Name = "ShopCoins",
	Position = UDim2.new(0, 16, 0, 38),
	Size = UDim2.new(1, -32, 0, 22),
	Text = "Tes pièces : 0",
	TextSize = 17,
	TextColor3 = Color3.fromRGB(255, 220, 120),
	TextXAlignment = Enum.TextXAlignment.Left,
})
shopCoins.Parent = shopFrame

local shopList = Instance.new("ScrollingFrame")
shopList.Name = "List"
shopList.Position = UDim2.new(0, 12, 0, 66)
shopList.Size = UDim2.new(1, -24, 1, -78)
shopList.BackgroundTransparency = 1
shopList.BorderSizePixel = 0
shopList.ScrollBarThickness = 6
shopList.CanvasSize = UDim2.fromOffset(0, 0)
shopList.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopList.Parent = shopFrame

local shopListLayout = Instance.new("UIListLayout")
shopListLayout.Padding = UDim.new(0, 8)
shopListLayout.SortOrder = Enum.SortOrder.LayoutOrder
shopListLayout.Parent = shopList

local function notify(text)
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, 0, 0, 30)
	toast.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	toast.BackgroundTransparency = 0.25
	toast.Font = Enum.Font.GothamBold
	toast.Text = text
	toast.TextSize = 17
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.TextStrokeTransparency = 0.4
	toast.BorderSizePixel = 0
	toast.Parent = notifyContainer

	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 8)
	toastCorner.Parent = toast

	task.delay(3, function()
		local fade = TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

local function updateHud()
	coinsLabel.Text = "🪙 " .. state.coins
	incomeLabel.Text = "+" .. state.income .. "/min"
	animauxLabel.Text = "🦁 " .. state.animaux
	rifleLabel.Text = "🔫 " .. state.rifleName
	rangeLabel.Text = "Lunette niveau " .. state.zoomLevel .. "/3  •  Portée " .. state.rifleRange .. " m"
	shopCoins.Text = "Tes pièces : " .. state.coins
end

local function refreshShop()
	for _, child in shopList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for order, rifle in RIFLES do
		local row = Instance.new("Frame")
		row.Name = rifle.id
		row.Size = UDim2.new(1, -8, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(34, 34, 46)
		row.BorderSizePixel = 0
		row.LayoutOrder = order
		row.Parent = shopList

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = row

		local nameLabel = makeLabel({
			Position = UDim2.new(0, 10, 0, 4),
			Size = UDim2.new(1, -130, 0, 22),
			Text = rifle.name,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		nameLabel.Parent = row

		local statsLabel = makeLabel({
			Position = UDim2.new(0, 10, 0, 26),
			Size = UDim2.new(1, -130, 0, 20),
			Text = "Portée " .. rifle.range .. " • Zoom x" .. rifle.zoom,
			TextSize = 14,
			TextColor3 = Color3.fromRGB(190, 190, 200),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		statsLabel.Parent = row

		local buyButton = Instance.new("TextButton")
		buyButton.AnchorPoint = Vector2.new(1, 0.5)
		buyButton.Position = UDim2.new(1, -8, 0.5, 0)
		buyButton.Size = UDim2.fromOffset(100, 34)
		buyButton.Font = Enum.Font.GothamBold
		buyButton.TextSize = 14
		buyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		buyButton.BorderSizePixel = 0
		buyButton.Parent = row

		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 8)
		buttonCorner.Parent = buyButton

		local owned = table.find(state.rifles, rifle.id) ~= nil
		if owned and state.rifleId == rifle.id then
			buyButton.Text = "Équipé"
			buyButton.BackgroundColor3 = Color3.fromRGB(60, 130, 80)
			buyButton.AutoButtonColor = false
		elseif owned then
			buyButton.Text = "Équiper"
			buyButton.BackgroundColor3 = Color3.fromRGB(70, 90, 160)
			buyButton.MouseButton1Click:Connect(function()
				actionEvent:FireServer("equip", rifle.id)
			end)
		else
			buyButton.Text = "Acheter " .. rifle.price
			buyButton.BackgroundColor3 = Color3.fromRGB(180, 130, 40)
			buyButton.MouseButton1Click:Connect(function()
				actionEvent:FireServer("buy", rifle.id)
			end)
		end
	end
end

local function setShopOpen(open)
	shopOpen = open
	shopFrame.Visible = open
	if open then
		refreshShop()
	end
end

shopButton.MouseButton1Click:Connect(function()
	setShopOpen(not shopOpen)
end)

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.FilterDescendantsInstances = { player.Character or player.CharacterAdded:Wait() }

player.CharacterAdded:Connect(function(character)
	raycastParams.FilterDescendantsInstances = { character }
end)

local function drawBeam(fromPosition, toPosition)
	local distance = (toPosition - fromPosition).Magnitude
	if distance < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 230, 140)
	beam.Size = Vector3.new(0.12, 0.12, distance)
	beam.CFrame = CFrame.lookAt(fromPosition, toPosition) * CFrame.new(0, 0, -distance / 2)
	beam.Transparency = 0.2
	beam.Parent = workspace

	local tween = TweenService:Create(beam, TweenInfo.new(0.2), { Transparency = 1 })
	tween:Play()
	Debris:AddItem(beam, 0.3)
end

local function shoot()
	if shopOpen then
		return
	end
	local now = os.clock()
	if now - lastShot < 0.35 then
		return
	end
	lastShot = now

	local origin = camera.CFrame.Position
	local direction = camera.CFrame.LookVector

	local result = workspace:Raycast(origin, direction * 2000, raycastParams)
	local hitPosition = origin + direction * 2000
	if result then
		hitPosition = result.Position
	end
	drawBeam(origin + direction * 2, hitPosition)
	drawMuzzleFlash()
	playSound("snap.mp3", 0.55, 0.6)

	shootEvent:FireServer(origin, direction)
end

local function setScoped(active)
	if scoped == active then
		return
	end
	scoped = active
	scopeFrame.Visible = active
	crosshair.Visible = not active

	if active then
		playSound("swoosh.wav", 1.4, 0.35)
	end

	local targetFov = active and state.zoomFov or 70
	local tween = TweenService:Create(camera, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = targetFov })
	tween:Play()
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		shoot()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setScoped(true)
	elseif input.KeyCode == Enum.KeyCode.B then
		setShopOpen(not shopOpen)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		setScoped(false)
	end
end)

syncEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	for key, value in payload do
		state[key] = value
	end
	updateHud()
	if shopOpen then
		refreshShop()
	end
end)

local function showHitMarker()
	local marker = Instance.new("Frame")
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(26, 26)
	marker.BackgroundTransparency = 1
	marker.Parent = screenGui

	for _, rotation in { 45, -45 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.fromOffset(24, 3)
		line.Rotation = rotation
		line.BackgroundColor3 = Color3.fromRGB(255, 240, 150)
		line.BorderSizePixel = 0
		line.Parent = marker
	end

	local tween = TweenService:Create(marker, TweenInfo.new(0.35), { Size = UDim2.fromOffset(40, 40) })
	tween:Play()
	task.delay(0.35, function()
		marker:Destroy()
	end)
end

notifyEvent.OnClientEvent:Connect(function(text)
	if type(text) == "string" then
		notify(text)
		if string.find(text, "✅", 1, true) then
			showHitMarker()
			playSound("electronicpingshort.wav", 1.15, 0.5)
		elseif string.find(text, "💨", 1, true) then
			playSound("swoosh.wav", 0.9, 0.5)
		elseif string.find(text, "🎯", 1, true) then
			playSound("electronicpingshort.wav", 0.75, 0.5)
		end
	end
end)

if UserInputService.TouchEnabled then
	local fireButton = Instance.new("TextButton")
	fireButton.Name = "FireButton"
	fireButton.AnchorPoint = Vector2.new(1, 1)
	fireButton.Position = UDim2.new(1, -20, 1, -80)
	fireButton.Size = UDim2.fromOffset(110, 110)
	fireButton.BackgroundColor3 = Color3.fromRGB(200, 60, 50)
	fireButton.BackgroundTransparency = 0.25
	fireButton.Text = "TIRER"
	fireButton.Font = Enum.Font.GothamBold
	fireButton.TextSize = 22
	fireButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	fireButton.BorderSizePixel = 0
	fireButton.Parent = screenGui

	local fireCorner = Instance.new("UICorner")
	fireCorner.CornerRadius = UDim.new(1, 0)
	fireCorner.Parent = fireButton

	fireButton.Activated:Connect(shoot)

	local scopeButton = Instance.new("TextButton")
	scopeButton.Name = "ScopeButton"
	scopeButton.AnchorPoint = Vector2.new(1, 1)
	scopeButton.Position = UDim2.new(1, -150, 1, -80)
	scopeButton.Size = UDim2.fromOffset(110, 110)
	scopeButton.BackgroundColor3 = Color3.fromRGB(70, 90, 160)
	scopeButton.BackgroundTransparency = 0.25
	scopeButton.Text = "LUNETTE"
	scopeButton.Font = Enum.Font.GothamBold
	scopeButton.TextSize = 18
	scopeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	scopeButton.BorderSizePixel = 0
	scopeButton.Parent = screenGui

	local scopeCorner = Instance.new("UICorner")
	scopeCorner.CornerRadius = UDim.new(1, 0)
	scopeCorner.Parent = scopeButton

	scopeButton.Activated:Connect(function()
		setScoped(not scoped)
	end)
end

updateHud()
