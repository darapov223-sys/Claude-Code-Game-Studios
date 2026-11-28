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

return LobbyService
