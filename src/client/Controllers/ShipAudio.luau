--!strict
--[[
	ShipAudio

	Joue les sons du vaisseau (Data/ShipSounds). Ceux de la scène du passager sont créés au
	lancement : un Sound tout neuf démarre en retard.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local ShipSounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("ShipSounds"))

local ShipAudio = {}

local scene: { [string]: Sound } = {}
local fades: { [Sound]: Tween } = {}

-- Crée un son, sans le jouer.
function ShipAudio.create(name: string, parent: Instance): Sound
	local clip = ShipSounds[name]
	local sound = Instance.new("Sound")
	sound.Name = "Vaisseau_" .. name
	sound.SoundId = clip.id
	sound.Volume = clip.volume
	sound.PlaybackSpeed = clip.speed or 1
	sound.Looped = clip.looped == true
	if clip.range then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = clip.range.Min
		sound.RollOffMaxDistance = clip.range.Max
	end
	sound.Parent = parent
	return sound
end

for name, clip in ShipSounds do
	if not clip.range then
		scene[name] = ShipAudio.create(name, SoundService)
	end
end

local function cancelFade(sound: Sound)
	local fade = fades[sound]
	if fade then
		fades[sound] = nil
		fade:Cancel()
	end
end

-- Son de la scène du passager. Un son en boucle déjà lancé continue.
function ShipAudio.play(name: string, volume: number?)
	local sound = scene[name]
	cancelFade(sound)
	sound.Volume = volume or ShipSounds[name].volume
	if not (sound.Looped and sound.Playing) then
		sound.TimePosition = 0
		sound:Play()
	end
end

-- Coupe un son de la scène en douceur.
function ShipAudio.stop(name: string, time: number)
	local sound = scene[name]
	if not sound.Playing or fades[sound] then
		return
	end
	local fade = TweenService:Create(sound, TweenInfo.new(time), { Volume = 0 })
	fades[sound] = fade
	fade.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			fades[sound] = nil
			sound:Stop()
		end
	end)
	fade:Play()
end

return ShipAudio
