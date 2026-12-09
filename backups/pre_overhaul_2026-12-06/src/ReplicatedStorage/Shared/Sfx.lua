-- Plays sounds from SoundConfig. Server: 3D sounds on a part, heard by everyone nearby.
-- Client: Sfx.Play(name) without a parent plays a local 2D sound (UI, music stings).
-- Every sound goes through SoundService.Master.<Group> so the volume sliders control it.
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Config = require(script.Parent.SoundConfig)

local Sfx = {}

local function groups()
	local master = SoundService:FindFirstChild("Master")
	if not master then
		if RunService:IsClient() then
			master = SoundService:WaitForChild("Master", 5)
		else
			master = Instance.new("SoundGroup")
			master.Name = "Master"
			for _, n in ipairs({ "SFX", "UI", "Music" }) do
				local g = Instance.new("SoundGroup")
				g.Name = n
				g.Parent = master
			end
			master.Parent = SoundService
		end
	end
	return master
end

function Sfx.Group(name)
	local master = groups()
	return master and master:FindFirstChild(name)
end

local last = setmetatable({}, { __mode = "k" }) -- [parent] = { [name] = time }

local function make(name, cfg)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = cfg.Id
	s.Volume = cfg.Volume or 0.5
	s.PlaybackSpeed = cfg.Speed or 1
	s.Looped = cfg.Looped == true
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = cfg.MaxDist or 60
	s.SoundGroup = Sfx.Group(cfg.Group or "SFX")
	return s
end

-- parent: BasePart/Attachment for a 3D sound; nil on the client for a 2D sound.
function Sfx.Play(name, parent)
	local cfg = Config[name]
	if not cfg or cfg.Id == "" then return end
	local key = parent or Sfx
	local t = os.clock()
	last[key] = last[key] or {}
	if cfg.Gap and last[key][name] and t - last[key][name] < cfg.Gap then return end
	last[key][name] = t
	local s = make(name, cfg)
	if parent then
		s.Parent = parent
		s:Play()
		if cfg.Length then task.delay(cfg.Length, function() s:Stop() end) end
		Debris:AddItem(s, 6)
	else
		s.Parent = SoundService
		s:Play()
		Debris:AddItem(s, 8)
	end
	return s
end

-- Looping 2D sound (music); returns the Sound so the caller can stop it.
function Sfx.Loop(name)
	local cfg = Config[name]
	if not cfg or cfg.Id == "" then return end
	local s = make(name, cfg)
	s.Looped = true
	s.Parent = SoundService
	s:Play()
	return s
end

return Sfx
