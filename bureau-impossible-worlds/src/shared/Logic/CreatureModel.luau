--[[
	CreatureModel — процедурная 3D-модель существа (Крими и другие).
	Используется для питомцев, галереи и витрин. Модель собирается из
	эллипсоидов (SpecialMesh Sphere), граней и неоновых деталей.

	Когда будут готовы настоящие MeshPart-модели (Blender → Studio), можно
	положить их в ReplicatedStorage.Assets.Creatures/<PetId> — Build сначала
	ищет готовую модель и только потом собирает процедурную.

	Структура модели (её читает клиентский PetController для анимаций):
	  Root (невидимый, PrimaryPart)
	  Body, Eye_L, Eye_R, Pupil_L, Pupil_R, Shine_L, Shine_R, Cheek_L, Cheek_R,
	  Ear_L, Ear_R, Tail, Wing_L, Wing_R, Horn_L, Horn_R, Fluff_*
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureModel = {}

local function makePart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material, offset: CFrame, root: BasePart, meshScale: Vector3?)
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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = root.CFrame * offset
	if meshScale then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = meshScale
		mesh.Parent = part
	end
	part:SetAttribute("Offset", offset)
	part.Parent = model
	return part
end

local function addEyes(model, root, s, y, z, spread, eyeSize)
	for _, side in { -1, 1 } do
		local suffix = side < 0 and "_L" or "_R"
		local eyeOffset = CFrame.new(side * spread * s, y * s, z * s)
		makePart(model, "Eye" .. suffix, Vector3.one * eyeSize * s, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, eyeOffset, root, Vector3.new(1, 1.15, 0.6))
		makePart(model, "Pupil" .. suffix, Vector3.one * eyeSize * 0.68 * s, Color3.fromRGB(25, 30, 60), Enum.Material.Glass, eyeOffset * CFrame.new(0, -0.02 * s, -eyeSize * 0.22 * s), root, Vector3.new(1, 1.15, 0.5))
		makePart(model, "Shine" .. suffix, Vector3.one * eyeSize * 0.24 * s, Color3.fromRGB(255, 255, 255), Enum.Material.Neon, eyeOffset * CFrame.new(eyeSize * 0.14 * s, eyeSize * 0.2 * s, -eyeSize * 0.36 * s), root, Vector3.new(1, 1, 0.5))
		makePart(model, "Cheek" .. suffix, Vector3.one * eyeSize * 0.45 * s, Color3.fromRGB(255, 150, 190), Enum.Material.SmoothPlastic, CFrame.new(side * (spread + eyeSize * 0.45) * s, (y - eyeSize * 0.55) * s, (z + 0.06) * s), root, Vector3.new(1, 0.6, 0.3))
	end
end

local function addGlow(model, primary: BasePart, color: Color3, s: number)
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = color
	light.Range = 8 * s
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = primary

	local attachment = Instance.new("Attachment")
	attachment.Name = "FxAttachment"
	attachment.Parent = primary

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25 * s), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sparkles.Lifetime = NumberRange.new(0.6, 1.2)
	sparkles.Rate = 4
	sparkles.Speed = NumberRange.new(0.5, 1.5)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = attachment
end

-- Возвращает Model. colors = { Primary, Secondary, Glow } (см. Pets.ResolveForm)
function CreatureModel.Build(petId: string, def, colors, scale: number?): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local readyFolder = assets and assets:FindFirstChild("Creatures")
	local ready = readyFolder and readyFolder:FindFirstChild(petId)
	if ready and ready:IsA("Model") then
		local copy = ready:Clone()
		copy:SetAttribute("PetId", petId)
		return copy
	end

	local shape = def.Shape
	local s = (shape.Size or 1.4) * (scale or 1)
	local primary = colors.Primary
	local secondary = colors.Secondary
	local glow = colors.Glow

	local model = Instance.new("Model")
	model.Name = petId
	model:SetAttribute("PetId", petId)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.5
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local body
	if shape.Body == "Puff" then
		body = makePart(model, "Body", Vector3.one * 1.6 * s, primary, Enum.Material.SmoothPlastic, CFrame.new(0, 0, 0), root, Vector3.new(1, 0.92, 1))
		-- Пушистые "облачка" вокруг тела
		local fluffs = {
			{ 0.62, 0.35, 0.1 }, { -0.62, 0.35, 0.1 }, { 0.5, -0.45, 0.2 }, { -0.5, -0.45, 0.2 },
			{ 0, 0.7, 0.15 }, { 0, -0.65, -0.1 }, { 0.3, 0.2, 0.62 }, { -0.3, 0.2, 0.62 },
		}
		for i, f in fluffs do
			makePart(model, "Fluff_" .. i, Vector3.one * 0.7 * s, i % 2 == 0 and primary or primary:Lerp(Color3.new(1, 1, 1), 0.35), Enum.Material.SmoothPlastic, CFrame.new(f[1] * s, f[2] * s, f[3] * s), root, Vector3.new(1, 1, 1))
		end
		makePart(model, "Belly", Vector3.one * 0.9 * s, secondary:Lerp(Color3.new(1, 1, 1), 0.5), Enum.Material.SmoothPlastic, CFrame.new(0, -0.25 * s, -0.55 * s), root, Vector3.new(1, 0.9, 0.4))
		addEyes(model, root, s, 0.18, -0.68, 0.3, 0.52)
		if shape.Ears then
			for _, side in { -1, 1 } do
				local suffix = side < 0 and "_L" or "_R"
				if petId == "Kreemi" then
					-- у Крими ушки торчат в стороны, чтобы не закрывать рожки
					makePart(model, "Ear" .. suffix, Vector3.new(0.38, 0.8, 0.28) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(side * 0.78 * s, 0.5 * s, 0) * CFrame.Angles(0, 0, -side * 1.15), root, Vector3.new(1, 1, 1))
					makePart(model, "EarTip" .. suffix, Vector3.new(0.2, 0.26, 0.18) * s, glow, Enum.Material.Neon, CFrame.new(side * 1.1 * s, 0.66 * s, 0) * CFrame.Angles(0, 0, -side * 1.15), root, Vector3.new(1, 1, 1))
				else
					makePart(model, "Ear" .. suffix, Vector3.new(0.4, 0.9, 0.3) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(side * 0.45 * s, 0.9 * s, 0) * CFrame.Angles(0, 0, -side * 0.35), root, Vector3.new(1, 1, 1))
					makePart(model, "EarTip" .. suffix, Vector3.new(0.22, 0.3, 0.2) * s, glow, Enum.Material.Neon, CFrame.new(side * 0.6 * s, 1.3 * s, 0) * CFrame.Angles(0, 0, -side * 0.35), root, Vector3.new(1, 1, 1))
				end
			end
		end
		if shape.Tail then
			makePart(model, "Tail", Vector3.new(0.45, 0.45, 0.9) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(0, -0.1 * s, 0.85 * s) * CFrame.Angles(0.5, 0, 0), root, Vector3.new(1, 1, 1))
			makePart(model, "TailTip", Vector3.one * 0.38 * s, glow, Enum.Material.Neon, CFrame.new(0, 0.18 * s, 1.25 * s), root, Vector3.new(1, 1, 1))
		end
		-- Крими: густой мех и кристальные рожки — фирменный силуэт
		if petId == "Kreemi" then
			local light = primary:Lerp(Color3.new(1, 1, 1), 0.35)
			local n = 0
			for ring, ringInfo in { { 0.45, 9 }, { 0.05, 11 }, { -0.4, 9 } } do
				local y, count = ringInfo[1], ringInfo[2]
				local r = math.sqrt(math.max(0, 0.78 ^ 2 - y * y))
				for k = 1, count do
					local a = (k + ring * 0.5) / count * math.pi * 2
					n += 1
					-- спереди мех реже, чтобы не закрывать мордочку
					if not (math.sin(a) < -0.6 and y > -0.2) then
						makePart(model, "Fluff_" .. (n + 10), Vector3.one * 0.5 * s, n % 2 == 0 and light or primary, Enum.Material.Fabric, CFrame.new(math.cos(a) * r * s, y * s, math.sin(a) * r * s), root, Vector3.new(1, 1, 1))
					end
				end
			end
			for _, side in { -1, 1 } do
				local suffix = side < 0 and "_L" or "_R"
				local main = makePart(model, "Horn" .. suffix, Vector3.new(0.17, 0.8, 0.17) * s, glow, Enum.Material.Glass, CFrame.new(side * 0.25 * s, 1.05 * s, 0.05 * s) * CFrame.Angles(0, 0, -side * 0.35), root, nil)
				local inner = makePart(model, "HornTineIn" .. suffix, Vector3.new(0.11, 0.36, 0.11) * s, glow, Enum.Material.Glass, CFrame.new(side * 0.25 * s, 1.42 * s, 0.05 * s) * CFrame.Angles(0, 0, side * 0.35), root, nil)
				local outer = makePart(model, "HornTineOut" .. suffix, Vector3.new(0.1, 0.32, 0.1) * s, glow, Enum.Material.Glass, CFrame.new(side * 0.42 * s, 1.29 * s, 0.05 * s) * CFrame.Angles(0, 0, -side * 1.0), root, nil)
				for _, part in { main, inner, outer } do
					part.Transparency = 0.1
					part.Reflectance = 0.2
				end
				makePart(model, "HornTip" .. suffix, Vector3.one * 0.2 * s, glow, Enum.Material.Neon, CFrame.new(side * 0.39 * s, 1.43 * s, 0.05 * s), root, Vector3.new(1, 1, 1))
				makePart(model, "HornTipIn" .. suffix, Vector3.one * 0.15 * s, glow, Enum.Material.Neon, CFrame.new(side * 0.19 * s, 1.59 * s, 0.05 * s), root, Vector3.new(1, 1, 1))
				-- лапки
				makePart(model, "Foot" .. suffix, Vector3.new(0.42, 0.25, 0.5) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(side * 0.35 * s, -0.75 * s, -0.15 * s), root, Vector3.new(1, 1, 1))
			end
		end
	elseif shape.Body == "Crystal" then
		local material = shape.Metal and Enum.Material.Metal or Enum.Material.Glass
		body = makePart(model, "Body", Vector3.new(1.1, 1.1, 1.1) * s, primary, material, CFrame.Angles(0, math.rad(45), math.rad(45)), root, nil)
		body.Reflectance = shape.Metal and 0.35 or 0.1
		makePart(model, "Core", Vector3.one * 0.8 * s, glow, Enum.Material.Neon, CFrame.new(), root, Vector3.new(1, 1, 1))
		for i = 1, 4 do
			local angle = (i / 4) * math.pi * 2
			local spike = makePart(model, "Fluff_" .. i, Vector3.new(0.35, 0.9, 0.35) * s, secondary, material, CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.55 * s, 0.45 * s) * CFrame.Angles(-0.5, 0, 0), root, nil)
			spike.Reflectance = 0.1
		end
		addEyes(model, root, s, 0.05, -0.8, 0.28, 0.45)
	elseif shape.Body == "Drop" then
		body = makePart(model, "Body", Vector3.new(1.5, 1.9, 1.5) * s, primary, Enum.Material.SmoothPlastic, CFrame.new(0, 0.1 * s, 0), root, Vector3.new(1, 1, 1))
		makePart(model, "Fluff_1", Vector3.new(0.6, 0.8, 0.6) * s, primary:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.SmoothPlastic, CFrame.new(0, 1.0 * s, 0) * CFrame.Angles(0.3, 0, 0), root, Vector3.new(1, 1, 1))
		makePart(model, "Belly", Vector3.new(0.9, 1.0, 0.4) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(0, -0.2 * s, -0.6 * s), root, Vector3.new(1, 1, 1))
		addEyes(model, root, s, 0.25, -0.62, 0.28, 0.48)
		if shape.Ears then
			for _, side in { -1, 1 } do
				local suffix = side < 0 and "_L" or "_R"
				makePart(model, "Ear" .. suffix, Vector3.new(0.35, 1.0, 0.25) * s, glow, Enum.Material.Neon, CFrame.new(side * 0.5 * s, 0.95 * s, 0.1 * s) * CFrame.Angles(0, 0, -side * 0.6), root, Vector3.new(1, 1, 1))
			end
		end
	elseif shape.Body == "Star" then
		body = makePart(model, "Body", Vector3.one * 1.2 * s, primary, Enum.Material.Neon, CFrame.new(), root, Vector3.new(1, 1, 1))
		for i = 1, 5 do
			local angle = (i / 5) * math.pi * 2
			makePart(model, "Fluff_" .. i, Vector3.new(0.4, 0.8, 0.4) * s, secondary, Enum.Material.Neon, CFrame.Angles(0, 0, angle) * CFrame.new(0, 0.75 * s, 0.1 * s), root, Vector3.new(1, 1, 1))
		end
		addEyes(model, root, s, 0.08, -0.5, 0.22, 0.42)
	else -- Dragon
		body = makePart(model, "Body", Vector3.new(1.3, 1.2, 1.9) * s, primary, Enum.Material.SmoothPlastic, CFrame.new(0, 0, 0.2 * s), root, Vector3.new(1, 1, 1))
		makePart(model, "Belly", Vector3.new(0.9, 0.8, 1.5) * s, secondary, Enum.Material.SmoothPlastic, CFrame.new(0, -0.3 * s, 0.1 * s), root, Vector3.new(1, 1, 1))
		local head = makePart(model, "Head", Vector3.new(1.2, 1.1, 1.2) * s, primary, Enum.Material.SmoothPlastic, CFrame.new(0, 0.65 * s, -0.75 * s), root, Vector3.new(1, 1, 1))
		head:SetAttribute("Bob", true)
		addEyes(model, root, s, 0.78, -1.28, 0.27, 0.42)
		for _, side in { -1, 1 } do
			local suffix = side < 0 and "_L" or "_R"
			makePart(model, "Horn" .. suffix, Vector3.new(0.2, 0.6, 0.2) * s, glow, Enum.Material.Neon, CFrame.new(side * 0.32 * s, 1.3 * s, -0.6 * s) * CFrame.Angles(0.4, 0, -side * 0.3), root, nil)
			local wing = Instance.new("WedgePart")
			wing.Name = "Wing" .. suffix
			wing.Size = Vector3.new(0.12, 1.1 * s, 1.5 * s)
			wing.Color = glow
			wing.Material = Enum.Material.Glass
			wing.Transparency = 0.25
			wing.Anchored = true
			wing.CanCollide = false
			wing.CanQuery = false
			wing.CanTouch = false
			wing.CastShadow = false
			local wingOffset = CFrame.new(side * 0.85 * s, 0.55 * s, 0.2 * s) * CFrame.Angles(0, 0, side * 0.5)
			wing.CFrame = root.CFrame * wingOffset
			wing:SetAttribute("Offset", wingOffset)
			wing.Parent = model
		end
		makePart(model, "Tail", Vector3.new(0.45, 0.45, 1.3) * s, primary, Enum.Material.SmoothPlastic, CFrame.new(0, -0.1 * s, 1.35 * s) * CFrame.Angles(0.35, 0, 0), root, Vector3.new(1, 1, 1))
		makePart(model, "TailTip", Vector3.one * 0.35 * s, glow, Enum.Material.Neon, CFrame.new(0, 0.15 * s, 1.95 * s), root, Vector3.new(1, 1, 1))
	end

	addGlow(model, body, glow, s)
	model:SetAttribute("Scale", s)
	return model
end

-- Перекрашивает уже собранную модель (смена формы / скина)
function CreatureModel.Recolor(model: Model, def, colors)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Root" then
			local name = part.Name
			if name == "Body" or name == "Head" or string.find(name, "^Fluff") or name == "Tail" then
				part.Color = (name == "Fluff_2" or name == "Fluff_4") and colors.Primary:Lerp(Color3.new(1, 1, 1), 0.35) or colors.Primary
			elseif string.find(name, "Tip") or name == "Core" or name == "AntennaOrb" or string.find(name, "^Horn") or string.find(name, "^Wing") then
				part.Color = colors.Glow
			elseif string.find(name, "^Ear") or string.find(name, "^Foot") or name == "Belly" or name == "Antenna" then
				part.Color = colors.Secondary
			end
		elseif part:IsA("PointLight") then
			part.Color = colors.Glow
		elseif part:IsA("ParticleEmitter") then
			part.Color = ColorSequence.new(colors.Glow)
		end
	end
end

return CreatureModel
