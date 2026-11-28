--[[
	Main (Script, ServerScriptService/Server/Main)
	Точка входа сервера: подключает все сервисы в правильном порядке.
	Сначала у всех вызывается Init (создание данных и ссылок),
	затем Start (подписки и запуск). Загрузка профилей стартует последней,
	чтобы к приходу игрока все системы уже были готовы.
]]

local Lighting = game:GetService("Lighting")

local Services = script.Parent:WaitForChild("Services")

local order = {
	"SecurityService",
	"PlayerDataService",
	"EconomyService",
	"InventoryService",
	"ProgressionService",
	"QuestService",
	"PetService",
	"ShopService",
	"DailyRewardService",
	"LeaderboardService",
	"SocialService",
	"ExpeditionService",
	"PuzzleService",
	"ToolService",
	"LobbyService",
	"WorldService",
	"BaseService",
}

local registry = {}
for _, name in order do
	registry[name] = require(Services:WaitForChild(name))
end

-- Базовая атмосфера (клиент плавно меняет её по зонам)
local function ensure(className: string, name: string)
	local existing = Lighting:FindFirstChild(name)
	if existing then
		return existing
	end
	local effect = Instance.new(className)
	effect.Name = name
	effect.Parent = Lighting
	return effect
end
local atmosphere = ensure("Atmosphere", "Atmosphere")
atmosphere.Density = 0.25
atmosphere.Haze = 0.9
atmosphere.Glare = 0.3
atmosphere.Color = Color3.fromRGB(200, 220, 245)
atmosphere.Decay = Color3.fromRGB(110, 120, 170)
local bloom = ensure("BloomEffect", "Bloom")
bloom.Intensity = 0.9
bloom.Size = 30
bloom.Threshold = 1.2
local grade = ensure("ColorCorrectionEffect", "Grade")
grade.Saturation = 0.28
grade.Contrast = 0.06
ensure("SunRaysEffect", "SunRays").Intensity = 0.08
local sky = ensure("Sky", "Sky")
sky.StarCount = 3000
sky.CelestialBodiesShown = true
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.8

for _, name in order do
	registry[name]:Init(registry)
end
for _, name in order do
	if name ~= "PlayerDataService" then
		registry[name]:Start()
	end
end
registry.PlayerDataService:Start()

print("[Bureau] Сервер запущен. Режим: " .. (registry.ExpeditionService.IsExpeditionServer and "экспедиция" or "лобби") .. (registry.ExpeditionService.LocalMode and " (Studio/локальный)" or ""))
