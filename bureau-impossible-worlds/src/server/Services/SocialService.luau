--[[
	SocialService — настройки игрока, вступление, эмоции и "дай пять".
	"Дай пять": если два игрока рядом делают эмоцию "Привет!" в течение
	3 секунд — оба получают "помощь другу" (один раз на пару за сессию).
	Никакой личной информации не передаётся: только встроенные функции Roblox.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shop = require(Shared.Config.Shop)

local SocialService = {}
SocialService.LastWave = {} -- [player] = os.clock()
SocialService.HighFived = {} -- ["minId:maxId"] = true
local services

function SocialService:Init(registry)
	services = registry
end

function SocialService:Start()
	services.SecurityService:OnEvent("Settings", { Args = { "table" }, Rate = 2 }, function(player, settings)
		self:SaveSettings(player, settings)
	end)

	services.SecurityService:OnEvent("IntroFinished", { Args = {}, Rate = 1 }, function(player)
		local d = services.PlayerDataService:Get(player)
		if d and not d.IntroDone then
			d.IntroDone = true
			services.PlayerDataService:Changed(player, "IntroDone")
			services.QuestService:Record(player, "Intro", 1)
		end
	end)

	services.SecurityService:OnEvent("Emote", { Args = { "string" }, Rate = 1 }, function(player, emoteId)
		self:PlayEmote(player, emoteId)
	end)

	Players.PlayerRemoving:Connect(function(player)
		self.LastWave[player] = nil
	end)
end

function SocialService:SaveSettings(player: Player, settings)
	local d = services.PlayerDataService:Get(player)
	if not d then
		return
	end
	local s = d.Settings
	if type(settings.Music) == "number" then
		s.Music = math.clamp(settings.Music, 0, 1)
	end
	if type(settings.Sfx) == "number" then
		s.Sfx = math.clamp(settings.Sfx, 0, 1)
	end
	if type(settings.LowGraphics) == "boolean" then
		s.LowGraphics = settings.LowGraphics
	end
	if type(settings.CameraShake) == "boolean" then
		s.CameraShake = settings.CameraShake
	end
	services.PlayerDataService:Changed(player, "Settings")
end

function SocialService:PlayEmote(player: Player, emoteId: string)
	local d = services.PlayerDataService:Get(player)
	local item = Shop.Items[emoteId]
	if not d or not item or item.Kind ~= "Emote" or not d.Cosmetics.Owned[emoteId] then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	-- Эмоцию видят все: атрибут на персонаже читает клиентский EmoteController
	character:SetAttribute("Emote", emoteId .. ":" .. tostring(os.clock()))
	services.PetService:Emote(player, "Happy")

	if emoteId == "Emote_Wave" then
		local now = os.clock()
		self.LastWave[player] = now
		for _, other in Players:GetPlayers() do
			if other ~= player and self.LastWave[other] and now - self.LastWave[other] <= 3 then
				local otherChar = other.Character
				local otherRoot = otherChar and otherChar:FindFirstChild("HumanoidRootPart")
				if otherRoot and (otherRoot.Position - root.Position).Magnitude <= 10 then
					local a, b = math.min(player.UserId, other.UserId), math.max(player.UserId, other.UserId)
					local key = a .. ":" .. b
					if not self.HighFived[key] then
						self.HighFived[key] = true
						for _, p in { player, other } do
							services.SecurityService:Notify(p, "Дай пять! Вы помогли друг другу.", "Reward", "🙌")
							services.QuestService:Record(p, "HelpPlayer", 1)
							services.EconomyService:Grant(p, { Coins = 25 }, nil, true)
						end
					end
				end
			end
		end
	end
end

return SocialService
