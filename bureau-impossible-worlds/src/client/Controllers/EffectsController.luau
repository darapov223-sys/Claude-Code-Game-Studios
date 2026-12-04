--[[
	EffectsController — визуальная и звуковая обратная связь на каждое
	важное действие: награды, уровни, находки, телепорт, загадки, эмоции.
	Эффекты короткие и не закрывают игровое пространство.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Items = require(Shared.Config.Items)
local Pets = require(Shared.Config.Pets)
local Shop = require(Shared.Config.Shop)
local Kit = require(script.Parent.Parent.UI.Kit)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)

local EffectsController = {}
local T = Kit.Theme
local fader
local localPlayer = Players.LocalPlayer

local function shake(intensity: number, duration: number)
	local settings = State.Get("Settings")
	if settings and settings.CameraShake == false then
		return
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > duration then
			conn:Disconnect()
			return
		end
		local k = intensity * (1 - t / duration)
		local camera = workspace.CurrentCamera
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(math.random(-10, 10) / 10 * k), math.rad(math.random(-10, 10) / 10 * k), 0)
	end)
end
EffectsController.Shake = shake

function EffectsController.Banner(text: string, sub: string?, color: Color3?, duration: number?)
	local banner = Kit.Panel(Kit.Root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(560, sub and 120 or 86),
		BackgroundColor3 = T.Bg,
		ZIndex = 30,
	})
	local stroke = banner:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color or T.Gold
		stroke.Thickness = 3
		stroke.Transparency = 0
	end
	Kit.Text(banner, text, 40, { Font = T.Title, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 46), TextColor3 = color or T.Gold, ZIndex = 31 })
	if sub then
		Kit.Text(banner, sub, 22, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 66), Size = UDim2.new(1, -20, 0, 40), ZIndex = 31 })
	end
	local scale = Kit.Make("UIScale", banner, { Scale = 0.3 })
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(duration or 2.6, function()
		TweenService:Create(scale, TweenInfo.new(0.25), { Scale = 0 }):Play()
		task.wait(0.3)
		banner:Destroy()
	end)
end

-- Летящие значки (монеты/кристаллы) от центра к счётчику валют
local function flyIcons(emoji: string, count: number)
	for i = 1, math.min(count, 8) do
		local icon = Kit.Make("TextLabel", Kit.Root, {
			Text = emoji,
			TextScaled = true,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(34, 34),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.random(-80, 80), 0.55, math.random(-40, 40)),
			ZIndex = 40,
		})
		task.delay(i * 0.05, function()
			local tween = TweenService:Create(icon, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(110, 40), TextTransparency = 0.3 })
			tween:Play()
			tween.Completed:Connect(function()
				icon:Destroy()
			end)
		end)
	end
end

local function worldText(position: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 50)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = T.Title
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(1.4), { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function()
		anchor:Destroy()
	end)
end

local function fade(toAlpha: number, seconds: number)
	TweenService:Create(fader, TweenInfo.new(seconds), { BackgroundTransparency = toAlpha }):Play()
end
EffectsController.Fade = fade

local function scanRing(radius: number)
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = T.Accent
	ring.Transparency = 0.4
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	local tween = TweenService:Create(ring, TweenInfo.new(1.1, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, radius * 2, radius * 2), Transparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		ring:Destroy()
	end)
end

local function fireworks()
	local origin = Vector3.new(0, 40, 0)
	for i = 1, 6 do
		task.delay(i * 0.35, function()
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.Transparency = 1
			p.Size = Vector3.one
			p.CFrame = CFrame.new(origin + Vector3.new(math.random(-40, 40), math.random(0, 10), math.random(-40, 40)))
			p.Parent = workspace
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(({ T.Pink, T.Gold, T.Accent, T.Green })[i % 4 + 1])
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
			e.Speed = NumberRange.new(20, 35)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Lifetime = NumberRange.new(1, 1.6)
			e.Drag = 3
			e.Acceleration = Vector3.new(0, -8, 0)
			e.Rate = 0
			e.Parent = p
			e:Emit(80)
			SoundController.Play("Reward", p.Position, 0.6)
			task.delay(2, function()
				p:Destroy()
			end)
		end)
	end
end

local function watchEmotes(player: Player)
	local function hook(character: Model)
		character:GetAttributeChangedSignal("Emote"):Connect(function()
			local raw = character:GetAttribute("Emote") or ""
			local emoteId = string.match(raw, "^([%w_]+):")
			local item = emoteId and Shop.Items[emoteId]
			local head = character:FindFirstChild("Head")
			if not item or not head then
				return
			end
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(90, 90)
			gui.StudsOffset = Vector3.new(0, 3, 0)
			gui.AlwaysOnTop = true
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.TextScaled = true
			label.Text = item.Icon or "🙂"
			label.Parent = gui
			gui.Parent = head
			TweenService:Create(gui, TweenInfo.new(1.8), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
			task.delay(1.8, function()
				gui:Destroy()
			end)
			if player == localPlayer and emoteId ~= "Emote_Wave" then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Jump = true
				end
			end
		end)
	end
	if player.Character then
		hook(player.Character)
	end
	player.CharacterAdded:Connect(hook)
end


-- «Звёздный забег»: таймер и счётчик сверху, свои звёзды видны сквозь стены,
-- чужие звёзды (забег другого игрока) скрыты.
local rush = { Hud = nil, Label = nil, EndsAt = 0, Got = 0, Total = 0 }

local function rushText()
	local left = math.max(0, math.ceil(rush.EndsAt - os.clock()))
	return string.format("⭐ %d / %d    ⏱️ %d", rush.Got, rush.Total, left)
end

local function decorateStar(part: Instance)
	if not part:IsA("BasePart") or part.Name ~= "Star" then
		return
	end
	if part:GetAttribute("Owner") ~= localPlayer.UserId then
		part.LocalTransparencyModifier = 1
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
				d.Enabled = false
			end
		end
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(34, 34)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = part
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.Text = "⭐"
	icon.TextScaled = true
	icon.Parent = gui
end

local function watchStars()
	local function hook(folder: Instance)
		folder.DescendantAdded:Connect(function(d)
			task.defer(decorateStar, d)
		end)
		for _, d in folder:GetDescendants() do
			decorateStar(d)
		end
	end
	local existing = workspace:FindFirstChild("StarRush")
	if existing then
		hook(existing)
	end
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "StarRush" then
			hook(child)
		end
	end)
	-- звёзды медленно вращаются (только у себя на экране, сервер не нагружаем)
	RunService.RenderStepped:Connect(function(dt)
		local folder = workspace:FindFirstChild("StarRush")
		if not folder or rush.Total == 0 then
			return
		end
		for _, star in folder:GetDescendants() do
			if star.Name == "Star" and star:IsA("BasePart") then
				local spin = CFrame.new(star.Position) * CFrame.Angles(0, dt * 2, 0) * CFrame.new(-star.Position)
				for _, ray in star:GetChildren() do
					if ray:IsA("BasePart") then
						ray.CFrame = spin * ray.CFrame
					end
				end
			end
		end
	end)
end

local function rushStart(params)
	rush.Total = params.Total or 0
	rush.Got = 0
	rush.EndsAt = os.clock() + (params.Duration or 45)
	if rush.Hud then
		rush.Hud:Destroy()
	end
	local hud = Kit.Make("Frame", Kit.Root, {
		Name = "StarRushHud",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(260, 52),
		BackgroundColor3 = Color3.fromRGB(30, 25, 60),
		BackgroundTransparency = 0.2,
		ZIndex = 20,
	})
	Kit.Corner(hud, 16)
	Kit.Stroke(hud, T.Gold, 2)
	rush.Label = Kit.Text(hud, rushText(), 26, { Size = UDim2.fromScale(1, 1), TextColor3 = T.Gold, ZIndex = 21 })
	rush.Hud = hud
	EffectsController.Banner("⭐ Звёздный забег!", "Беги, прыгай, лезь на крыши — собери все звёзды", T.Gold, 2.6)
	SoundController.Play("LevelUp", nil, 1.4)
	task.spawn(function()
		while rush.Hud == hud and hud.Parent do
			rush.Label.Text = rushText()
			task.wait(0.25)
		end
	end)
end

local function rushStar(params)
	rush.Got = params.Got or rush.Got + 1
	if rush.Label then
		rush.Label.Text = rushText()
	end
	worldText(params.Position, "+⭐", T.Gold)
	SoundController.Play("Crystal", params.Position, 1 + rush.Got * 0.05)
end

local function rushEnd(params)
	if rush.Hud then
		rush.Hud:Destroy()
		rush.Hud = nil
	end
	rush.Total = 0
	if params.All then
		EffectsController.Banner("🏆 Все звёзды собраны!", "Ты — самый быстрый исследователь Бюро", T.Gold, 3.4)
		fireworks()
	else
		EffectsController.Banner("⏱️ Время вышло!", "Собрано звёзд: " .. (params.Got or 0) .. " из " .. (params.Total or 0) .. ". Попробуй ещё!", T.Accent, 3)
	end
end

function EffectsController.Init()
	fader = Kit.Make("Frame", Kit.Root, {
		Name = "Fader",
		Size = UDim2.new(1, 0, 1, 80),
		Position = UDim2.fromOffset(0, -60),
		BackgroundColor3 = Color3.fromRGB(200, 240, 255),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Active = false,
	})
	for _, p in Players:GetPlayers() do
		watchEmotes(p)
	end
	Players.PlayerAdded:Connect(watchEmotes)
	watchStars()

	Net.Get("Effect").OnClientEvent:Connect(function(name, params)
		params = params or {}
		if name == "Reward" then
			if params.Coins and params.Coins > 0 then
				flyIcons("🪙", math.ceil(params.Coins / 40))
			end
			if params.Crystals and params.Crystals > 0 then
				flyIcons("💎", params.Crystals)
			end
		elseif name == "LevelUp" then
			SoundController.Play("LevelUp")
			EffectsController.Banner("Уровень " .. params.Level .. "!", "Ты становишься настоящим исследователем", T.Gold, 3)
			shake(0.4, 0.4)
		elseif name == "QuestDone" then
			EffectsController.Banner("Задание выполнено!", params.Title, T.Green, 2.4)
		elseif name == "Achievement" then
			EffectsController.Banner((params.Icon or "🏅") .. " Достижение!", params.Title, T.Gold, 3)
		elseif name == "Collect" then
			local def = Items.Get(params.ItemId)
			local label = def and def.Name or "Золотая снежинка"
			worldText(params.Position, "+" .. (params.Count or 1) .. " " .. label .. ((params.Coins and params.Coins > 0) and ("  +" .. params.Coins .. "🪙") or ""), def and def.Color or T.Gold)
			SoundController.Play("Collect", params.Position)
		elseif name == "PortalEnter" then
			SoundController.Play("Portal")
			fade(0, 0.6)
			task.delay(4, function()
				fade(1, 0.8)
			end)
		elseif name == "PortalFailed" then
			fade(1, 0.4)
		elseif name == "BackInLobby" then
			fade(1, 0.8)
			EffectsController.Banner("С возвращением в Бюро!", params.Completed and "Экспедиция завершена" or nil, T.Accent, 2.4)
		elseif name == "Countdown" then
			EffectsController.Banner(tostring(params.Value), "Портал открывается…", T.Accent, 0.9)
			SoundController.Play("Click", nil, 0.8 + (4 - params.Value) * 0.2)
		elseif name == "ScanPulse" then
			scanRing(params.Radius or 40)
			SoundController.Play("Scan")
		elseif name == "Chime" then
			SoundController.Play("Crystal", params.Position, params.Pitch)
		elseif name == "Wrong" then
			SoundController.Play("Error", params.Position)
		elseif name == "PuzzleSolved" then
			SoundController.Play("PuzzleSolved", params.Position)
			shake(0.6, 0.6)
		elseif name == "PetObtained" then
			local def = Pets.Get(params.PetId)
			if def then
				EffectsController.Banner("🐾 " .. def.Name .. "!", "Новое существо в коллекции", Pets.Rarities[def.Rarity].Color, 3)
				SoundController.Play("PetHappy")
			end
		elseif name == "KreemiRescued" then
			shake(0.3, 0.5)
		elseif name == "DragonStir" then
			shake(1.2, 1.5)
			EffectsController.Banner("🐉 Борей шевельнулся во сне…", "Тише! Не разбуди дракона", T.Accent, 2.6)
		elseif name == "Fireworks" then
			fireworks()
		elseif name == "LobbyEvent" then
			EffectsController.Banner("❄️ Аномальный снегопад!", "Лови золотые снежинки по всему залу", T.Gold, 3)
		elseif name == "Banner" then
			EffectsController.Banner(params.Title or "", params.Sub, T.Accent, params.Duration or 3)
		elseif name == "StarRushStart" then
			rushStart(params)
		elseif name == "StarRushStar" then
			rushStar(params)
		elseif name == "StarRushEnd" then
			rushEnd(params)
		elseif name == "Upgrade" then
			SoundController.Play("LevelUp", nil, 1.3)
		end
	end)
end

return EffectsController
