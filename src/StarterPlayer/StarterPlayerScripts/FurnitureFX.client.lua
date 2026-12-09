-- Furniture snap feedback: when the server marks a piece "Placed", every client gives it a small
-- drop-and-settle bounce, a dust puff at its feet and a green ring on the floor. Local visuals only.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local watched = setmetatable({}, { __mode = "k" })

local function puff(model)
	local cf, size = model:GetBoundingBox()
	local floor = cf.Position - Vector3.new(0, size.Y / 2 - 0.1, 0)
	local holder = Instance.new("Part")
	holder.Name = "SnapFX"
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Position = floor
	holder.Parent = workspace
	local att = Instance.new("Attachment")
	att.Parent = holder
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(236, 226, 205))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.5, 0.9)
	dust.Speed = NumberRange.new(4, 7)
	dust.SpreadAngle = Vector2.new(180, 10)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Drag = 6
	dust.Rate = 0
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	att.Position = Vector3.zero
	holder.Size = Vector3.new(math.max(1, size.X), 0.2, math.max(1, size.Z))
	dust.Parent = att
	dust:Emit(math.clamp(math.floor(size.X * size.Z / 2), 10, 28))
	-- green "it fits" ring
	local ring = Instance.new("Part")
	ring.Name = "SnapRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Color = Color3.fromRGB(61, 190, 106)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.35
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	local d = math.max(size.X, size.Z)
	ring.Size = Vector3.new(0.05, d * 0.8, d * 0.8)
	ring.CFrame = CFrame.new(floor + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = holder
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.05, d * 1.5, d * 1.5), Transparency = 1 }):Play()
	game:GetService("Debris"):AddItem(holder, 2)
end

local function bounce(model)
	local final = model:GetPivot()
	local t = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local k = math.min(1, t / 0.35)
		-- dropped from a little above, one small settle bounce
		local y = 0.7 * (1 - k) ^ 2 * math.abs(math.cos(k * math.pi * 1.5))
		if not model.Parent then conn:Disconnect() return end
		model:PivotTo(final + Vector3.new(0, y, 0))
		if k >= 1 then
			conn:Disconnect()
			model:PivotTo(final)
		end
	end)
end

local function watch(model)
	if watched[model] then return end
	watched[model] = true
	model:GetAttributeChangedSignal("Placed"):Connect(function()
		if model:GetAttribute("Placed") then
			bounce(model)
			puff(model)
		end
	end)
end

workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") and d:GetAttribute("Category") then watch(d) end
end)
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("Model") and d:GetAttribute("Category") then watch(d) end
end
