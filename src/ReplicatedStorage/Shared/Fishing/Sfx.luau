--!strict
-- Sfx (V2.2): Pooled fishing sound playback from FishingConfig.Sounds.Slots.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FishingConfig = require(script.Parent:WaitForChild("FishingConfig"))

local Sfx = {}

type Take = { Id: number, Start: number?, Length: number?, Gain: number? }
type Voice = { sound: Sound, pin: Attachment?, eq: EqualizerSoundEffect?, fade: Tween?, turn: number }
type Bank = {
	slot: any,
	takes: { Take },
	voices: { { Voice } },
	turn: { number },
	last: number,
	free: number,
	speed: number,
}

local VOICES = 2
local CUT = 0.08
local APART = 0.025
local _rng = Random.new()
local _banks: { [string]: Bank } = {}

local function ensureSfxGroup(): SoundGroup
	local existing = SoundService:FindFirstChild("SFX")
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local sg = Instance.new("SoundGroup")
	sg.Name = "SFX"
	sg.Volume = 1.0
	sg.Parent = SoundService
	return sg
end

local function makeVoice(name: string, slot: any, take: Take, anchor: Part?, flat: Instance): Voice
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. tostring(take.Id)
	s.SoundGroup = ensureSfxGroup()
	if take.Start or take.Length then
		local from = take.Start or 0
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(from, from + (take.Length or 600))
	end
	local pin: Attachment? = nil
	if anchor then
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = anchor
		pin = a
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = slot.Near or 30
		s.RollOffMaxDistance = slot.Far or 220
		s.Parent = a
	else
		s.Parent = flat
	end
	if slot.Reverb and slot.Reverb > 0 then
		local r = Instance.new("ReverbSoundEffect")
		r.DecayTime = slot.Reverb
		r.Density, r.Diffusion = 1, 1
		r.DryLevel, r.WetLevel = 0, -6
		r.Parent = s
	end
	local eq: EqualizerSoundEffect? = nil
	if slot.Tone then
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = 0, 0, 0
		e.Parent = s
		eq = e
	end
	return { sound = s, pin = pin, eq = eq, fade = nil, turn = 0 }
end

function Sfx.start(folder: Instance)
	local c = FishingConfig.Sounds
	if not c or c.Enabled == false or next(_banks) ~= nil then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "FishingSoundsAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = folder

	local flat = Instance.new("Folder")
	flat.Name = "STS_FishingSounds"
	flat.Parent = SoundService

	local all: { Instance } = {}
	for name, slot in pairs(c.Slots) do
		local takes = slot.Takes :: { Take }?
		if takes and #takes > 0 then
			local bank: Bank = { slot = slot, takes = takes, voices = {}, turn = {}, last = 0, free = 0, speed = 0 }
			for i, take in ipairs(takes) do
				bank.voices[i], bank.turn[i] = {}, 0
				for _ = 1, slot.Voices or VOICES do
					local v = makeVoice(name, slot, take, if slot.World then anchor else nil, flat)
					table.insert(bank.voices[i], v)
					table.insert(all, v.sound)
				end
			end
			_banks[name] = bank
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(all)
		end)
	end)
end

function Sfx.play(name: string, at: Vector3?, gain: number?)
	local c = FishingConfig.Sounds
	local bank = _banks[name]
	if not bank or not c or c.Enabled == false then
		return
	end
	local now = os.clock()
	if now < bank.free then
		return
	end
	local slot = bank.slot
	bank.free = now + (slot.Gap or 0)
	local n = #bank.takes
	local i = 1
	if n > 1 and bank.last == 0 then
		i = math.random(1, n)
	elseif n > 1 then
		i = math.random(1, n - 1)
		if i >= bank.last then
			i += 1
		end
	end
	bank.last = i
	local list = bank.voices[i]
	local k = bank.turn[i] % #list + 1
	bank.turn[i] = k
	local v = list[k]
	if v.fade then
		v.fade:Cancel()
		v.fade = nil
	end
	local take = bank.takes[i]
	if v.pin then
		local cam = workspace.CurrentCamera
		v.pin.WorldPosition = at or (if cam then cam.CFrame.Position else Vector3.zero)
	end
	local speed = 1
	local range = slot.Speed
	if range then
		speed = _rng:NextNumber(range[1], range[2])
		if math.abs(speed - bank.speed) < APART then
			speed = math.clamp(if speed + APART * 2 <= range[2] then speed + APART * 2 else speed - APART * 2, range[1], range[2])
		end
		bank.speed = speed
	end
	v.sound.PlaybackSpeed = speed
	local vary = 1 + _rng:NextNumber(-1, 1) * (slot.Vary or 0)
	if v.eq then
		local tilt = _rng:NextNumber(-1, 1) * (slot.Tone or 0)
		v.eq.LowGain, v.eq.HighGain = tilt, -tilt
	end
	local length = take.Length
	if slot.Roam and length then
		local from = (take.Start or 0) + _rng:NextNumber(0, slot.Roam)
		v.sound.PlaybackRegion = NumberRange.new(from, from + length)
	end
	v.sound.Volume = (slot.Volume or 0.5) * (take.Gain or 1) * (c.Volume or 1) * (gain or 1) * vary
	v.sound:Play()
	if length then
		local out = math.min(slot.Fade or CUT, length * 0.5)
		v.turn += 1
		local mine = v.turn
		task.delay((length - out) / speed, function()
			if v.turn == mine then
				local t = TweenService:Create(v.sound, TweenInfo.new(out / speed, Enum.EasingStyle.Linear), { Volume = 0 })
				v.fade = t
				t:Play()
			end
		end)
	end
end

function Sfx.hold(name: string, time: number)
	local bank = _banks[name]
	if bank then
		bank.free = math.max(bank.free, os.clock() + time)
	end
end

return Sfx
