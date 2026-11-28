--[[
	LobbyService — живое лобби: взаимодействия с объектами, разговоры с NPC,
	секреты (пасхалки) и регулярное лобби-событие "Аномальный снегопад",
	во время которого все игроки вместе собирают золотые снежинки.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local GameConfig = require(Shared.Config.GameConfig)

local Build = require(script.Parent.Parent:WaitForChild("World").Build)

local LobbyService = {}
LobbyService.EventInterval = 300 -- секунд между лобби-событиями
LobbyService.EventDuration = 60
local services
local lobby

local SECRETS = {
	LobbyDuck = { Text = "Пи-пи! Ты нашёл резиновую утку Бюро.", Reward = { Coins = 75, Xp = 40 } },
	LobbyVent = { Text = "В вентиляции записка: «Дракон любит тишину…»", Reward = { Coins = 100, Xp = 60 } },
	LobbyCat = { Text = "Кот-голограмма мурлычет. Ты забрался на самый верх!", Reward = { Coins = 150, Crystals = 1, Xp = 80 } },
}

function LobbyService:Init(registry)
	services = registry
end

function LobbyService:Start() end

local function noraLines(player: Player): { string }
	local d = services.PlayerDataService:Get(player)
	if not d then
		return { "Добро пожаловать в Бюро!" }
	end
	local quest = Quests.Story[d.Story.Index]
	if not d.IntroDone then
		return { "О, новый исследователь! Я доктор Нора.", "В холодильнике обнаружена аномалия. Подойди к терминалу!" }
	end
	if not quest then
		return { "Ты прошёл весь первый мир — невероятно!", "Скоро мы откроем старый телевизор. Следи за новостями Бюро." }
	end
	local lines = { "Текущее задание: «" .. quest.Title .. "».", quest.Description }
	if d.Pets.Kreemi then
		table.insert(lines, "Крими выглядит счастливым рядом с тобой!")
	else
		table.insert(lines, "Говорят, маленькое существо спряталось в Кристальной пещере…")
	end
	return lines
end

function LobbyService:Setup(lobbyInfo)
	lobby = lobbyInfo
	for _, prompt in lobby.Prompts do
		local action = prompt:GetAttribute("Action")
		if action then
			prompt.Triggered:Connect(function(player)
				if not services.PlayerDataService:IsLoaded(player) then
					return
				end
				if action == "ClaimDaily" then
					services.DailyRewardService:Claim(player)
				elseif action == "SellAll" then
					services.InventoryService:SellAll(player)
				elseif action == "ShowPet" then
					services.PetService:ShowOff(player)
				elseif action == "Talk" then
					services.SecurityService:Fire(player, "Dialog", "Доктор Нора", noraLines(player))
				elseif action == "Secret" then
					self:FindSecret(player, prompt:GetAttribute("Secret"))
				elseif action == "StarRush" then
					self:StartStarRush(player)
				elseif action == "Memory" then
					self:StartMemory(player)
				end
			end)
		end
	end
	task.spawn(function()
		while true do
			task.wait(self.EventInterval)
			if #Players:GetPlayers() > 0 then
				self:RunSnowfallEvent()
			end
		end
	end)
	-- Холодильник "дышит": лёгкая вибрация и вспышки света (видят все)
	task.spawn(function()
		local door = lobby.FridgeDoor
		local base = door.CFrame
		while door.Parent do
			task.wait(math.random(8, 14))
			for _ = 1, 6 do
				door.CFrame = base * CFrame.new(math.random(-10, 10) / 100, 0, 0)
				task.wait(0.05)
			end
			door.CFrame = base
		end
	end)
end

function LobbyService:FindSecret(player: Player, secretId: string?)
	local secret = secretId and SECRETS[secretId]
	local d = services.PlayerDataService:Get(player)
	if not secret or not d then
		return
	end
	if d.Secrets[secretId] then
		services.SecurityService:Notify(player, "Этот секрет уже найден. Ищи другие!", "Info", "🔍")
		return
	end
	d.Secrets[secretId] = true
	services.PlayerDataService:Changed(player, "Secrets")
	services.SecurityService:Notify(player, secret.Text, "Secret", "🤫")
	services.EconomyService:Grant(player, secret.Reward, "Секрет Бюро")
end

-- Лобби-событие: золотые снежинки по всему залу на минуту
function LobbyService:RunSnowfallEvent()
	services.SecurityService:FireAll("Notify", { Text = "Аномальный снегопад! Собирай золотые снежинки вместе с друзьями!", Kind = "Event", Icon = "❄️" })
	services.SecurityService:FireAll("Effect", "LobbyEvent", { Duration = self.EventDuration })
	local folder = Build.Folder(workspace, "SnowfallEvent")
	local origin = GameConfig.Lobby.Origin
	local collected = {} -- [flake] = { [player] = true }
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2
		local radius = 25 + (i % 4) * 14
		local pos = origin + Vector3.new(math.cos(a) * radius, 3 + (i % 3) * 2, math.sin(a) * radius)
		local flake = Build.Part(folder, { Name = "GoldenFlake", Size = Vector3.new(1.6, 1.6, 0.3), CFrame = CFrame.new(pos) * CFrame.Angles(0, a, math.rad(45)), Color = Color3.fromRGB(255, 215, 110), Material = Enum.Material.Neon, CanCollide = false })
		Build.Light(flake, Color3.fromRGB(255, 220, 140), 8, 1.2)
		Build.Float(flake, 0.6, 1.5)
		local prompt = Build.Prompt(flake, "Поймать", "Золотая снежинка", 0, 8)
		collected[flake] = {}
		prompt.Triggered:Connect(function(player)
			if collected[flake][player] or not services.PlayerDataService:IsLoaded(player) then
				return
			end
			collected[flake][player] = true
			services.EconomyService:Grant(player, { Coins = 15, Xp = 10 }, nil, true)
			services.SecurityService:Fire(player, "Effect", "Collect", { Position = flake.Position, ItemId = "GoldenFlake", Count = 1, Coins = 15 })
		end)
	end
	task.wait(self.EventDuration)
	for flake in collected do
		TweenService:Create(flake, TweenInfo.new(1), { Transparency = 1 }):Play()
	end
	task.wait(1.2)
	folder:Destroy()
end

---------------------------------------------------------------------------
-- «Звёздный забег»: личная мини-игра на время. Звёзды разбросаны по всему
-- залу, на крышах и уступах. Собираешь касанием — бежишь, прыгаешь, лезешь.
---------------------------------------------------------------------------
LobbyService.StarRush = {
	Stars = 15,
	Duration = 45,
	Cooldown = 20,
	CoinsPerStar = 5,
	XpPerStar = 4,
	AllBonus = { Coins = 60, Xp = 40 },
}
local runs = {} -- [player] = { Folder, Left, Got, EndsAt }
local lastRun = {} -- [player] = os.clock()

local function starPositions(count: number): { Vector3 }
	local origin = GameConfig.Lobby.Origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local events = workspace:FindFirstChild("StarRush")
	if events then
		table.insert(ignore, events)
	end
	params.FilterDescendantsInstances = ignore
	local result = {}
	local tries = 0
	while #result < count and tries < count * 12 do
		tries += 1
		local a = math.random() * math.pi * 2
		local r = 14 + math.random() * 96
		local from = origin + Vector3.new(math.cos(a) * r, 90, math.sin(a) * r)
		local hit = workspace:Raycast(from, Vector3.new(0, -120, 0), params)
		if hit and hit.Instance.CanCollide and hit.Position.Y < origin.Y + 55 and hit.Normal.Y > 0.6 then
			local pos = hit.Position + Vector3.new(0, 3, 0)
			local ok = true
			for _, other in result do
				if (other - pos).Magnitude < 14 then
					ok = false
					break
				end
			end
			if ok then
				table.insert(result, pos)
			end
		end
	end
	return result
end

local function endRun(player: Player, finished: boolean)
	local run = runs[player]
	if not run then
		return
	end
	runs[player] = nil
	lastRun[player] = os.clock()
	if run.Folder then
		run.Folder:Destroy()
	end
	if player.Parent then
		services.SecurityService:Fire(player, "Effect", "StarRushEnd", { Got = run.Got, Total = run.Total, All = finished })
	end
end

function LobbyService:StartStarRush(player: Player)
	if runs[player] then
		services.SecurityService:Notify(player, "Забег уже идёт — собирай звёзды!", "Info", "⭐")
		return
	end
	local cfg = self.StarRush
	local since = os.clock() - (lastRun[player] or -999)
	if since < cfg.Cooldown then
		services.SecurityService:Notify(player, "Отдышись! Новый забег через " .. math.ceil(cfg.Cooldown - since) .. " сек.", "Info", "⏱️")
		return
	end
	local positions = starPositions(cfg.Stars)
	if #positions == 0 then
		return
	end
	local root = workspace:FindFirstChild("StarRush") or Build.Folder(workspace, "StarRush")
	local folder = Build.Folder(root, "Run_" .. player.UserId)
	local run = { Folder = folder, Got = 0, Total = #positions, Left = #positions }
	runs[player] = run
	local gold = Color3.fromRGB(255, 215, 90)
	for i, pos in positions do
		local star = Build.Part(folder, { Name = "Star", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(pos), Color = gold, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
		star:SetAttribute("Owner", player.UserId)
		for k = 0, 2 do
			local ray = Build.Part(star, { Name = "Ray", Size = Vector3.new(0.35, 4.4, 0.35), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(k * 60)), Color = gold, Material = Enum.Material.Neon, CanCollide = false, CanTouch = false, CanQuery = false })
			ray:SetAttribute("Owner", player.UserId)
		end
		Build.Light(star, gold, 10, 1.6)
		Build.Particles(star, "Sparkle", gold, 6)
		local taken = false
		star.Touched:Connect(function(hit)
			if taken or runs[player] ~= run then
				return
			end
			local character = player.Character
			if not character or not hit:IsDescendantOf(character) then
				return
			end
			taken = true
			run.Got += 1
			run.Left -= 1
			star:Destroy()
			services.EconomyService:Grant(player, { Coins = cfg.CoinsPerStar, Xp = cfg.XpPerStar }, nil, true)
			services.SecurityService:Fire(player, "Effect", "StarRushStar", { Position = pos, Got = run.Got, Total = run.Total, Index = i })
			if run.Left <= 0 then
				services.EconomyService:Grant(player, cfg.AllBonus, "Звёздный забег — все звёзды!")
				endRun(player, true)
			end
		end)
	end
	services.SecurityService:Fire(player, "Effect", "StarRushStart", { Total = run.Total, Duration = cfg.Duration })
	task.delay(cfg.Duration, function()
		if runs[player] == run then
			endRun(player, false)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	endRun(player, false)
	lastRun[player] = nil
end)

---------------------------------------------------------------------------
-- «Кристальная память»: кристаллы играют мелодию, игрок повторяет её,
-- наступая на плиты. Каждый раунд мелодия длиннее. Одна игра за раз.
---------------------------------------------------------------------------
LobbyService.Memory = { MaxRounds = 8, CoinsPerRound = 10, XpPerRound = 6, FinalBonus = { Coins = 80, Crystals = 1, Xp = 50 } }
local memory = { Player = nil }

local function flashPad(entry, duration: number)
	local pad, gem = entry.Pad, entry.Gem
	pad.Material = Enum.Material.Neon
	pad.Transparency = 0
	gem.Material = Enum.Material.Neon
	gem.Size = Vector3.one * 2.2
	task.delay(duration, function()
		pad.Material = Enum.Material.Glass
		pad.Transparency = 0.25
		gem.Material = Enum.Material.Glass
		gem.Size = Vector3.one * 1.4
	end)
end

function LobbyService:StartMemory(player: Player)
	local pads = lobby and lobby.MemoryPads
	if not pads then
		return
	end
	if memory.Player and memory.Player.Parent then
		if memory.Player == player then
			services.SecurityService:Notify(player, "Игра уже идёт — слушай кристаллы!", "Info", "🎵")
		else
			services.SecurityService:Notify(player, memory.Player.DisplayName .. " сейчас играет. Подожди немного!", "Info", "⏳")
		end
		return
	end
	memory.Player = player
	local cfg = self.Memory
	local sequence = {}
	local round = 0
	local orb = lobby.MemoryOrb
	local function chime(i: number)
		services.SecurityService:Fire(player, "Effect", "Chime", { Position = pads[i].Pad.Position, Pitch = 0.7 + i * 0.2 })
	end
	services.SecurityService:Fire(player, "Effect", "Banner", { Title = "🎵 Кристальная память", Sub = "Смотри и слушай, потом наступи на плиты в том же порядке" })
	task.spawn(function()
		local won = false
		while player.Parent and round < cfg.MaxRounds do
			round += 1
			table.insert(sequence, math.random(1, 4))
			orb.Color = Color3.fromRGB(255, 220, 120)
			task.wait(1.2)
			-- показ
			local speed = math.max(0.35, 0.75 - round * 0.05)
			for _, i in sequence do
				flashPad(pads[i], speed)
				chime(i)
				task.wait(speed + 0.2)
			end
			orb.Color = Color3.fromRGB(120, 255, 160)
			-- повтор игроком
			local step = 1
			local failed = false
			local done = false
			local lastTouch = {}
			local conns = {}
			for i, entry in pads do
				table.insert(conns, entry.Pad.Touched:Connect(function(hit)
					if done or failed then
						return
					end
					local character = player.Character
					if not character or not hit:IsDescendantOf(character) then
						return
					end
					if lastTouch[i] and os.clock() - lastTouch[i] < 0.5 then
						return
					end
					lastTouch[i] = os.clock()
					flashPad(entry, 0.3)
					if sequence[step] == i then
						chime(i)
						step += 1
						if step > #sequence then
							done = true
						end
					else
						failed = true
						services.SecurityService:Fire(player, "Effect", "Wrong", { Position = entry.Pad.Position })
					end
				end))
			end
			local deadline = os.clock() + 6 + #sequence * 1.6
			while not done and not failed and os.clock() < deadline and player.Parent do
				task.wait(0.1)
			end
			for _, c in conns do
				c:Disconnect()
			end
			if not done then
				break
			end
			services.EconomyService:Grant(player, { Coins = cfg.CoinsPerRound, Xp = cfg.XpPerRound }, nil, true)
			services.SecurityService:Notify(player, "Раунд " .. round .. " пройден! +" .. cfg.CoinsPerRound .. " монет", "Puzzle", "🎵")
			if round >= cfg.MaxRounds then
				won = true
			end
		end
		orb.Color = Color3.fromRGB(200, 230, 255)
		if player.Parent then
			if won then
				services.EconomyService:Grant(player, cfg.FinalBonus, "Кристальная память — идеальный слух!")
				services.SecurityService:Fire(player, "Effect", "PuzzleSolved", { Position = orb.Position })
			else
				local passed = math.max(0, round - 1)
				services.SecurityService:Notify(player, "Мелодия сбилась. Пройдено раундов: " .. passed .. " из " .. cfg.MaxRounds .. ". Попробуй ещё!", "Info", "🎵")
			end
		end
		memory.Player = nil
	end)
end

return LobbyService