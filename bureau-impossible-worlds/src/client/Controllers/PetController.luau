--[[
	PetController — оживляет всех питомцев на экране (свой и чужих).
	Сервер создаёт модель и меняет атрибуты, а движение считается здесь:
	это плавно на любом устройстве и не тратит сеть.

	Состояния и анимации:
	  Idle      — парит рядом, покачивается, моргает
	  Happy     — подпрыгивает и кружится (находки, поглаживание)
	  Surprised — отскакивает, глаза большие, "!" (сканер нашёл аномалию)
	  Sleep     — хозяин стоит 20 с: глаза закрыты, медленно дышит, "Zzz"
	  Scared    — темнота без фонаря: дрожит и жмётся к хозяину
	  Morph     — смена формы: сжимается и раскрывается
	  Show      — "показать друзьям": взлетает и делает большой круг
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)

local PetController = {}
local localPlayer = Players.LocalPlayer
local pets = {} -- [model] = состояние
local DARK_ZONES = { CrystalCave = true, DragonCave = true }

local function bubble(model: Model, text: string, duration: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local old = root:FindFirstChild("PetBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PetBubble"
	gui.Size = UDim2.fromScale(2.5, 2.5)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = root
	if duration > 0 then
		task.delay(duration, function()
			if gui.Parent then
				gui:Destroy()
			end
		end)
	end
	return gui
end

local function burst(model: Model, count: number)
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d:Emit(count)
		end
	end
end

local function setup(model: Model)
	if pets[model] then
		return
	end
	local root = model:WaitForChild("Root", 5)
	if not root then
		return
	end
	local parts, offsets, sizes = {}, {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			table.insert(parts, d)
			offsets[d] = d:GetAttribute("Offset") or root.CFrame:ToObjectSpace(d.CFrame)
			sizes[d] = d.Size
		end
	end
	local state = {
		Model = model,
		Root = root,
		Parts = parts,
		Offsets = offsets,
		Sizes = sizes,
		Owner = model:GetAttribute("Owner"),
		CF = root.CFrame,
		Emote = "Idle",
		EmoteStart = 0,
		NextBlink = os.clock() + 2,
		Still = 0,
		Scale = 1,
		Phase = math.random() * 10,
	}
	pets[model] = state
	model:GetAttributeChangedSignal("Emote"):Connect(function()
		local raw = model:GetAttribute("Emote") or ""
		local emote = string.match(raw, "^(%a+)")
		if emote then
			state.Emote = emote
			state.EmoteStart = os.clock()
			if emote == "Happy" then
				burst(model, 12)
				bubble(model, "💖", 1.2)
			elseif emote == "Surprised" then
				bubble(model, "❗", 1.2)
			elseif emote == "Show" then
				burst(model, 30)
				bubble(model, "✨", 2)
			elseif emote == "Scared" then
				bubble(model, "😨", 1.5)
			elseif emote == "Morph" then
				burst(model, 25)
			end
		end
	end)
	-- Свой питомец: можно погладить
	if state.Owner == localPlayer.UserId then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Погладить"
		prompt.ObjectText = model:GetAttribute("PetName") or "Питомец"
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.G
		prompt.Parent = root
		prompt.Triggered:Connect(function()
			Net.Get("Pet"):FireServer("Pat")
		end)
	end
	model.Destroying:Connect(function()
		pets[model] = nil
	end)
end

local function update(state, dt: number, now: number)
	local owner = state.Owner and Players:GetPlayerByUserId(state.Owner)
	local character = owner and owner.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local camera = workspace.CurrentCamera
	local dist = (camera.CFrame.Position - hrp.Position).Magnitude
	if dist > 250 then
		return -- далеко: не тратим кадр
	end

	-- Стоит ли хозяин на месте (для сна)
	local speed = hrp.AssemblyLinearVelocity.Magnitude
	if speed < 0.5 then
		state.Still += dt
	else
		state.Still = 0
		if state.Emote == "Sleep" then
			state.Emote = "Idle"
			local b = state.Root:FindFirstChild("PetBubble")
			if b then
				b:Destroy()
			end
		end
	end
	local scared = false
	local zone = owner:GetAttribute("Zone")
	if zone and DARK_ZONES[zone] and not owner:GetAttribute("LanternOn") then
		scared = true
	end
	if state.Emote == "Idle" and state.Still > 20 then
		state.Emote = "Sleep"
		state.EmoteStart = now
		bubble(state.Model, "💤", 0)
	end

	local t = now - state.EmoteStart
	local emote = state.Emote
	if (emote == "Happy" and t > 1.3) or (emote == "Surprised" and t > 1.1) or (emote == "Show" and t > 2.2) or (emote == "Morph" and t > 0.9) or (emote == "Scared" and t > 1.5) then
		state.Emote = "Idle"
		emote = "Idle"
	end

	-- Куда лететь: сзади-справа от хозяина; испуганный — ближе
	local side = scared and 1.6 or 2.6
	local target = hrp.CFrame * CFrame.new(side, 0.4, side)
	local alpha = 1 - math.exp(-dt * (scared and 9 or 6))
	local pos = state.CF.Position:Lerp(target.Position, alpha)
	local look = hrp.CFrame.LookVector
	local flatDelta = Vector3.new(target.Position.X - pos.X, 0, target.Position.Z - pos.Z)
	if flatDelta.Magnitude > 0.6 then
		look = flatDelta.Unit
	end
	local base = CFrame.lookAt(pos, pos + look)
	state.CF = base

	local phase = state.Phase + now
	local y = math.sin(phase * 2.2) * 0.25
	local spin = 0
	local tilt = 0
	local scale = 1
	local eyeScale = 1
	local jitter = Vector3.zero
	if emote == "Happy" then
		y += math.abs(math.sin(t * 7)) * 1.4
		spin = math.min(t / 1.2, 1) * math.pi * 2
	elseif emote == "Surprised" then
		y += math.sin(math.min(t / 0.5, 1) * math.pi) * 1.6
		eyeScale = 1.35
		tilt = -0.3
	elseif emote == "Show" then
		y += math.sin(math.min(t / 2.2, 1) * math.pi) * 3
		spin = (t / 2.2) * math.pi * 4
		scale = 1 + math.sin(math.min(t / 2.2, 1) * math.pi) * 0.25
	elseif emote == "Morph" then
		scale = 0.4 + math.abs(math.cos(t / 0.9 * math.pi)) * 0.6
	elseif emote == "Sleep" then
		y = -0.6 + math.sin(phase * 0.8) * 0.08
		eyeScale = 0.12
		scale = 1 + math.sin(phase * 0.8) * 0.04
	end
	if scared then
		jitter = Vector3.new(math.random(-10, 10), 0, math.random(-10, 10)) / 120
		eyeScale = math.max(eyeScale, 1.2)
	end
	-- Моргание
	if emote ~= "Sleep" and now >= state.NextBlink then
		if now - state.NextBlink < 0.12 then
			eyeScale = 0.1
		else
			state.NextBlink = now + 2.5 + math.random() * 3
		end
	end

	local rootCf = base * CFrame.new(jitter + Vector3.new(0, y, 0)) * CFrame.Angles(tilt, spin, 0)
	local parts, cframes = {}, {}
	local scaleChanged = math.abs(scale - state.Scale) > 0.001
	state.Scale = scale
	for _, part in state.Parts do
		local offset = state.Offsets[part]
		local cf = rootCf * CFrame.new(offset.Position * scale) * (offset - offset.Position)
		table.insert(parts, part)
		table.insert(cframes, cf)
		local name = part.Name
		local isEye = string.find(name, "^Eye") or string.find(name, "^Pupil") or string.find(name, "^Shine")
		if isEye then
			local s = state.Sizes[part]
			part.Size = Vector3.new(s.X * scale, s.Y * scale * eyeScale, s.Z * scale)
		elseif scaleChanged then
			part.Size = state.Sizes[part] * scale
		end
	end
	table.insert(parts, state.Root)
	table.insert(cframes, rootCf)
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	-- Светятся слабее в страхе
	local glow = state.Model:FindFirstChild("Glow", true)
	if glow and glow:IsA("PointLight") then
		glow.Brightness = scared and 0.5 or 1.2
	end
end

function PetController.Init()
	for _, model in CollectionService:GetTagged("Pet") do
		task.spawn(setup, model)
	end
	CollectionService:GetInstanceAddedSignal("Pet"):Connect(function(model)
		task.spawn(setup, model)
	end)
	CollectionService:GetInstanceRemovedSignal("Pet"):Connect(function(model)
		pets[model] = nil
	end)
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		for model, state in pets do
			if model.Parent then
				update(state, dt, now)
			end
		end
	end)
end

return PetController
