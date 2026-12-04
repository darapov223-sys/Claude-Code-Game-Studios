--[[
	PuzzleService — загадки ледяного мира. Состояние у каждой экспедиции своё,
	все участники видят одно и то же (детали меняет сервер).

	  TotemSequence      — зажечь 4 тотема в порядке, который показывает древний камень.
	                       Открывает Crystal Cave.
	  Resonance (кооп)   — зарядить 4 кристалла так, чтобы все горели одновременно.
	                       Нужно min(игроков, 4) РАЗНЫХ участников. Соло — больше времени.
	                       Открывает камеру Крими.
	  Bells              — позвонить в 3 колокольчика за 8 секунд. Открывает тропу к Плюму.
	  Lanterns (кооп)    — зажечь 4 ледяных фонаря, стоя на плитах. Одному — успеть
	                       добежать, команде — встать на плиты одновременно. Мост к острову.
	  DragonDoor         — алтарь трёх рун. Открывает секретную пещеру дракона.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local PuzzleService = {}
local services

local RED = Color3.fromRGB(255, 90, 90)

function PuzzleService:Init(registry)
	services = registry
end

function PuzzleService:Start() end

local function inContext(ctx, player)
	return services.ExpeditionService:GetContext(player) == ctx
end

local function memberCount(ctx): number
	return services.ExpeditionService:CountMembers(ctx)
end

local function broadcast(ctx, name: string, ...)
	for member in ctx.Members do
		services.SecurityService:Fire(member, name, ...)
	end
end

local function openDoor(door: BasePart, sink: boolean?)
	if not door or not door.Parent then
		return
	end
	door.CanCollide = false
	local goal = { Transparency = 1 }
	if sink then
		goal.CFrame = door.CFrame * CFrame.new(0, -door.Size.Y, 0)
	end
	local tween = TweenService:Create(door, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), goal)
	tween:Play()
	tween.Completed:Connect(function()
		for _, child in door:GetChildren() do
			if child:IsA("BillboardGui") or child:IsA("Light") then
				child:Destroy()
			end
		end
	end)
end

-- Засчитать загадку всем участникам экспедиции
local function solved(ctx, puzzleId: string, title: string, coop: boolean, position: Vector3?)
	local count = memberCount(ctx)
	for member in ctx.Members do
		services.QuestService:Record(member, "PuzzleSolved:" .. puzzleId, 1)
		services.ProgressionService:Reward(member, "PuzzleSolved")
		services.EconomyService:Grant(member, { Coins = 40 + (coop and count * 10 or 0) }, nil, true)
		local progress = ctx.Progress[member]
		if progress then
			progress.Puzzles += 1
		end
		if coop and count >= 2 then
			services.QuestService:Record(member, "CoopChallenge", 1)
			services.QuestService:Record(member, "HelpPlayer", 1)
		end
		services.SecurityService:Notify(member, "Загадка решена: " .. title .. "!", "Puzzle", "🧩")
		services.PetService:Emote(member, "Happy")
	end
	broadcast(ctx, "Effect", "PuzzleSolved", { Id = puzzleId, Position = position })
	broadcast(ctx, "Puzzle", puzzleId, "Solved")
end

---------------------------------------------------------------------------
function PuzzleService:Setup(ctx, world)
	local state = { Alive = true }
	ctx.PuzzleState = state

	-------------------------------------------------------------------------
	-- Тотемы
	-------------------------------------------------------------------------
	local totem = world.Puzzles.TotemSequence
	state.Totem = { Step = 0, Solved = false, Busy = false }
	local function setTotem(t, on: boolean, color: Color3?)
		t.Orb.Transparency = on and 0 or 0.6
		t.Rune.Transparency = on and 0 or 0.6
		t.Orb.Color = color or t.Color
		t.Light.Brightness = on and 2.5 or 0
	end
	local function resetTotems(flashRed: boolean)
		for _, t in totem.Totems do
			setTotem(t, flashRed, flashRed and RED or nil)
		end
		if flashRed then
			task.delay(0.6, function()
				for _, t in totem.Totems do
					setTotem(t, false)
				end
			end)
		end
	end
	totem.HintPrompt.Triggered:Connect(function(player)
		local s = state.Totem
		if not inContext(ctx, player) or s.Solved or s.Busy then
			return
		end
		s.Busy = true
		s.Step = 0
		resetTotems(false)
		for _, index in totem.Sequence do
			local t = totem.Totems[index]
			setTotem(t, true)
			totem.HintOrb.Color = t.Color
			broadcast(ctx, "Effect", "Chime", { Position = t.Orb.Position, Pitch = 0.8 + index * 0.15 })
			task.wait(0.8)
			setTotem(t, false)
			task.wait(0.25)
		end
		totem.HintOrb.Color = Color3.fromRGB(240, 248, 255)
		s.Busy = false
	end)
	for _, t in totem.Totems do
		t.Prompt.Triggered:Connect(function(player)
			local s = state.Totem
			if not inContext(ctx, player) or s.Solved or s.Busy then
				return
			end
			local expected = totem.Sequence[s.Step + 1]
			if t.Index == expected then
				s.Step += 1
				setTotem(t, true)
				broadcast(ctx, "Effect", "Chime", { Position = t.Orb.Position, Pitch = 0.8 + t.Index * 0.15 })
				if s.Step == #totem.Sequence then
					s.Solved = true
					openDoor(totem.Door, false)
					solved(ctx, "TotemSequence", "Тотемы долины", false, totem.Door and totem.Door.Position)
					for member in ctx.Members do
						services.SecurityService:Notify(member, "Вход в Кристальную пещеру открыт!", "Zone", "💎")
					end
				end
			else
				s.Step = 0
				resetTotems(true)
				services.SecurityService:Notify(player, "Не тот порядок! Посмотри подсказку на древнем камне.", "Error", "❌")
				broadcast(ctx, "Effect", "Wrong", { Position = t.Orb.Position })
			end
		end)
	end

	-------------------------------------------------------------------------
	-- Кристаллы резонанса (совместная)
	-------------------------------------------------------------------------
	local res = world.Puzzles.Resonance
	state.Res = { Until = {}, By = {}, Solved = false }
	local CC = GameConfig.CoopCrystals
	local function chargeTime(): number
		local n = math.max(1, math.min(4, memberCount(ctx)))
		if n == 1 then
			return CC.ChargeSecondsSolo
		end
		return CC.ChargeSecondsTeam + (4 - n) * 2.5
	end
	local function paintCrystal(i: number, on: boolean)
		local c = res.Crystals[i]
		c.Part.Material = on and Enum.Material.Neon or Enum.Material.Glass
		c.Part.Color = on and Color3.fromRGB(120, 230, 255) or Color3.fromRGB(80, 110, 160)
		c.Light.Brightness = on and 3 or 0
	end
	for i, c in res.Crystals do
		c.Prompt.Triggered:Connect(function(player)
			local s = state.Res
			if not inContext(ctx, player) or s.Solved then
				return
			end
			local t = os.clock()
			local duration = chargeTime()
			s.Until[i] = t + duration
			s.By[i] = player
			paintCrystal(i, true)
			broadcast(ctx, "Effect", "Chime", { Position = c.Part.Position, Pitch = 0.9 + i * 0.12 })
			task.delay(duration, function()
				if not s.Solved and s.Until[i] and os.clock() >= s.Until[i] then
					paintCrystal(i, false)
					s.Until[i] = nil
					s.By[i] = nil
				end
			end)
			-- Проверка: все 4 горят и зарядили достаточно разных участников
			local lit, chargers = 0, {}
			for j = 1, #res.Crystals do
				if s.Until[j] and s.Until[j] > t then
					lit += 1
					local by = s.By[j]
					if by then
						chargers[by] = true
					end
				end
			end
			local distinct = 0
			for p in chargers do
				if inContext(ctx, p) then
					distinct += 1
				end
			end
			local needDistinct = math.min(4, memberCount(ctx))
			if lit >= #res.Crystals and distinct >= needDistinct then
				s.Solved = true
				res.Core.Transparency = 0
				res.Core.Size = Vector3.one * 5
				openDoor(res.Door, true)
				solved(ctx, "ResonanceCrystals", "Кристаллы резонанса", true, res.Core.Position)
			elseif lit >= #res.Crystals then
				services.SecurityService:Notify(player, "Кристаллы горят, но нужно " .. needDistinct .. " разных исследователя!", "Info", "🤝")
			else
				local n = memberCount(ctx)
				services.SecurityService:Notify(player, "Кристалл заряжен (" .. lit .. "/4). " .. (n > 1 and "Зовите друзей — быстрее!" or "Успей зажечь остальные!"), "Info", "💠")
			end
		end)
	end

	-------------------------------------------------------------------------
	-- Колокольчики эха
	-------------------------------------------------------------------------
	local bells = world.Puzzles.Bells
	state.Bells = { Rung = {}, Solved = false }
	for i, b in bells.Bells do
		b.Prompt.Triggered:Connect(function(player)
			local s = state.Bells
			if not inContext(ctx, player) or s.Solved then
				return
			end
			local t = os.clock()
			s.Rung[i] = t
			b.Light.Brightness = 3
			task.delay(1.2, function()
				b.Light.Brightness = 0
			end)
			broadcast(ctx, "Effect", "Chime", { Position = b.Part.Position, Pitch = 0.6 + i * 0.2 })
			local all = true
			for j = 1, #bells.Bells do
				if not s.Rung[j] or t - s.Rung[j] > 8 then
					all = false
				end
			end
			if all then
				s.Solved = true
				for index, step in bells.Steps do
					task.delay(index * 0.25, function()
						step.CanCollide = true
						TweenService:Create(step, TweenInfo.new(0.5), { Transparency = 0.15 }):Play()
					end)
				end
				solved(ctx, "EchoBells", "Колокольчики эха", false, b.Part.Position)
				for member in ctx.Members do
					services.SecurityService:Notify(member, "В лесу появилась тайная ледяная тропа!", "Zone", "🌲")
				end
			end
		end)
	end

	-------------------------------------------------------------------------
	-- Ледяные фонари (совместная, по плитам)
	-------------------------------------------------------------------------
	local lanterns = world.Puzzles.Lanterns
	state.Lanterns = { Until = {}, Solved = false }
	local function paintLantern(i: number, on: boolean)
		local l = lanterns.Plates[i]
		l.Flame.Transparency = on and 0 or 0.6
		l.Light.Brightness = on and 3 or 0
		l.Plate.Color = on and Color3.fromRGB(120, 200, 255) or Color3.fromRGB(70, 110, 160)
	end
	task.spawn(function()
		while state.Alive do
			task.wait(0.4)
			local s = state.Lanterns
			if s.Solved then
				break
			end
			local t = os.clock()
			local n = math.max(1, memberCount(ctx))
			local window = math.max(10, 30 - (n - 1) * 6)
			for i, l in lanterns.Plates do
				local platePos = l.Plate.Position
				for member in ctx.Members do
					local char = member.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root then
						local offset = root.Position - platePos
						if math.abs(offset.X) <= 3.6 and math.abs(offset.Z) <= 3.6 and offset.Y > -1 and offset.Y < 6 then
							if not s.Until[i] or s.Until[i] < t then
								broadcast(ctx, "Effect", "Chime", { Position = l.Flame.Position, Pitch = 1 + i * 0.1 })
							end
							s.Until[i] = t + window
						end
					end
				end
				local on = s.Until[i] ~= nil and s.Until[i] > t
				paintLantern(i, on)
			end
			local lit = 0
			for i = 1, #lanterns.Plates do
				if s.Until[i] and s.Until[i] > t then
					lit += 1
				end
			end
			if lit == #lanterns.Plates then
				s.Solved = true
				if lanterns.Barrier then
					lanterns.Barrier:Destroy()
				end
				for index, part in lanterns.Bridge do
					task.delay(index * 0.2, function()
						part.CanCollide = true
						TweenService:Create(part, TweenInfo.new(0.5), { Transparency = 0.2 }):Play()
					end)
				end
				solved(ctx, "IceLanterns", "Ледяные фонари", true, lanterns.Plates[1].Flame.Position)
			end
		end
	end)

	-------------------------------------------------------------------------
	-- Дверь трёх рун
	-------------------------------------------------------------------------
	local dragonDoor = world.Puzzles.DragonDoor
	state.Dragon = { Solved = false }
	dragonDoor.Prompt.Triggered:Connect(function(player)
		if not inContext(ctx, player) or state.Dragon.Solved then
			return
		end
		local runes = services.InventoryService:Count(player, "DragonRune")
		if runes < 3 then
			services.SecurityService:Notify(player, "Нужно 3 руны дракона (у тебя " .. runes .. "). Ищи их в пещере, лесу и на озере.", "Info", "🔷")
			return
		end
		state.Dragon.Solved = true
		for i, g in dragonDoor.Glyphs do
			task.delay(i * 0.4, function()
				g.Transparency = 0
			end)
		end
		task.delay(1.4, function()
			openDoor(dragonDoor.Door, true)
		end)
		solved(ctx, "DragonDoor", "Дверь трёх рун", false, dragonDoor.Door.Position)
		for member in ctx.Members do
			services.SecurityService:Notify(member, player.DisplayName .. " открыл путь в секретную пещеру!", "Zone", "🐉")
		end
	end)
end

function PuzzleService:SendState(ctx, player: Player)
	local s = ctx.PuzzleState
	if not s then
		return
	end
	services.SecurityService:Fire(player, "Puzzle", "All", {
		TotemSequence = s.Totem.Solved,
		ResonanceCrystals = s.Res.Solved,
		EchoBells = s.Bells.Solved,
		IceLanterns = s.Lanterns.Solved,
		DragonDoor = s.Dragon.Solved,
	})
end

function PuzzleService:Cleanup(ctx)
	if ctx.PuzzleState then
		ctx.PuzzleState.Alive = false
	end
end

return PuzzleService
