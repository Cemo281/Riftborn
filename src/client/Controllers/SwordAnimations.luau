--!strict
--[[
	SwordAnimations

	Les 2 coups du combo d'épée (R6), la garde (pose tenue quand l'épée est en main)
	et le déclenchement des effets de la lame (SlashEffects).

	- Coup publié (ID dans Data/Animations, section Combat) : chargé dans l'Animator du personnage,
	  donc vu par tous les joueurs.
	- ID "" : dans Studio, la séquence est construite ici et enregistrée pour un aperçu local ;
	  en jeu, play() renvoie false et le CombatController garde l'animation de Roblox.
	- Effets de la lame : chaque client les allume sur l'arme de chaque personnage quand l'Animator
	  de ce personnage joue un des coups. Les autres joueurs les voient donc aussi.

	Les poses sont écrites dans le repère de la pièce parente (le Torso pour les membres,
	la racine pour le Torso), en degrés, rotations appliquées Z puis X puis Y :
	- Torso : rx < 0 = penché en avant, ry > 0 = tourné à gauche, y < 0 = accroupi.
	- Bras : rx > 0 = levé vers l'avant (180 = au-dessus de la tête), rz = écarté sur le côté
	  (> 0 pour le bras droit, < 0 pour le gauche), ry = balayage horizontal (> 0 vers la gauche).
	- Jambes : rx > 0 = vers l'avant. Tête : ry > 0 = regarde à gauche.
	La lame de l'épée part du poing, perpendiculaire au bras.
	Les coups sont construits par tools/epee_coup.py : le geste est décrit par la direction de la lame
	et du torse, le bras balaie autour d'un seul axe (vrai arc), une pose par image à 30 images par seconde.
	CLIPS est écrit par tools/epee_video_clips.py : ne pas retoucher les clés à la main.
	Chaque coup part de la pose où le précédent finit.
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)
local SlashEffects = require(script.Parent.SlashEffects)

local SwordAnimations = {}

type Poses = { [string]: CFrame }
type Key = { time: number, poses: Poses, ease: string? }
export type Clip = {
	name: string, -- clé dans Data/Animations (section Combat)
	keys: { Key },
	length: number?, -- coups : fin de la pose tenue (secondes), on relâche ensuite en fondu
	trail: { number }?, -- coups : fenêtre de la traînée, { début, fin } en secondes
	looped: boolean?, -- garde : rejouée en boucle
	priority: string?, -- "Idle" pour la garde (la marche et la course passent par-dessus), sinon Action
}

local function p(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(math.rad(rx), math.rad(ry), math.rad(rz))
end

-- Rythme : celui de la vidéo (une image = 1/30 s).
local CLIPS: { Clip } = {
	-- Coup 1 : images 0 à 27 (30 par seconde).
	{
		name = "swing1",
		length = 0.9,
		trail = { 0.367, 0.6 },
		keys = {
			{ time = 0, poses = { -- image 0
				Torso = p(0, 0, 0, 0, -20, 0), Head = p(0, 0, 0, 0, 0, 0),
				["Right Arm"] = p(0, 0, 0, -25, 0, 6.28), ["Left Arm"] = p(-0.05, 0, 0, 0, 0, -2.083),
				["Right Leg"] = p(0, 0, 0, 6, 0, 3), ["Left Leg"] = p(0, 0, 0, -16, 0, -7),
			} },
			{ time = 0.033, poses = { -- image 1
				Torso = p(0, 0, 0, 0.129, -25.209, 0), Head = p(0, 0, 0, -0.052, 0, 0),
				["Right Arm"] = p(0.022, 0.014, 0.007, 9.139, -3.279, 24.142), ["Left Arm"] = p(-0.026, 0, 0, 0, -66.727, -22.321),
				["Right Leg"] = p(0, 0, 0, 5.871, 3.646, 2.992), ["Left Leg"] = p(0, 0, 0, -16.129, 3.649, -7.009),
			} },
			{ time = 0.067, poses = { -- image 2
				Torso = p(0, 0, 0, 0.438, -29.878, 0), Head = p(0, 0, 0, -0.175, 0, 0),
				["Right Arm"] = p(0.042, 0.031, 0.016, 42.524, 10.147, 53.735), ["Left Arm"] = p(-0.011, 0, 0, 0, -64.669, -36.104),
				["Right Leg"] = p(0, 0, 0, 5.566, 6.909, 2.947), ["Left Leg"] = p(0, 0, 0, -16.434, 6.93, -7.055),
			} },
			{ time = 0.1, poses = { -- image 3
				Torso = p(0, 0, 0, 0.881, -33.942, 0), Head = p(0, 0, 0, -0.353, 0, 0),
				["Right Arm"] = p(0.062, 0.052, 0.026, 59.598, 60.307, 114.776), ["Left Arm"] = p(-0.003, 0, 0, 0, -63.33, -47.9),
				["Right Leg"] = p(0, 0, 0, 5.131, 9.745, 2.85), ["Left Leg"] = p(0, 0, 0, -16.869, 9.804, -7.156),
			} },
			{ time = 0.133, poses = { -- image 4
				Torso = p(0, 0, 0, 1.417, -37.337, 0), Head = p(0, 0, 0, -0.567, 0, 0),
				["Right Arm"] = p(0.082, 0.075, 0.038, 48.23, 110.52, 169.39), ["Left Arm"] = p(0, 0, 0, 0, -61.905, -57.401),
				["Right Leg"] = p(0, 0, 0, 4.615, 12.109, 2.701), ["Left Leg"] = p(0, 0, 0, -17.385, 12.226, -7.312),
			} },
			{ time = 0.167, poses = { -- image 5
				Torso = p(0, 0, 0, 2, -40, 0), Head = p(0, 0, 0, -0.8, 0, 0),
				["Right Arm"] = p(0.1, 0.1, 0.05, 32.37, 140.138, -165.898), ["Left Arm"] = p(0, 0, 0, 0, -60, -65),
				["Right Leg"] = p(0, 0, 0, 4.059, 13.957, 2.515), ["Left Leg"] = p(0, 0, 0, -17.94, 14.148, -7.508),
			} },
			{ time = 0.2, poses = { -- image 6
				Torso = p(0, 0, 0, 3.041, -42.142, 0), Head = p(0, 0, 0, -1.216, 0, 0),
				["Right Arm"] = p(0.121, 0.137, 0.069, 16.933, 170.622, -151.395), ["Left Arm"] = p(-0.026, 0, -0.026, 0, -57.673, -72.871),
				["Right Leg"] = p(0, 0, 0, 3.069, 15.435, 2.186), ["Left Leg"] = p(0, 0, 0, -18.929, 15.757, -7.859),
			} },
			{ time = 0.233, poses = { -- image 7
				Torso = p(0, 0, 0, 4.354, -43.879, 0), Head = p(0, 0, 0, -1.742, 0, 0),
				["Right Arm"] = p(0.141, 0.18, 0.09, 1.682, -161.222, -145.626), ["Left Arm"] = p(-0.074, 0, -0.074, 0, -55.779, -80.63),
				["Right Leg"] = p(0, 0, 0, 1.829, 16.63, 1.748), ["Left Leg"] = p(0, 0, 0, -20.166, 17.129, -8.333),
			} },
			{ time = 0.267, poses = { -- image 8
				Torso = p(0, 0, 0, 5, -45, 0), Head = p(0, 0, 0, -2, 0, 0),
				["Right Arm"] = p(0.15, 0.2, 0.1, -8.552, -142.599, -145.931), ["Left Arm"] = p(-0.1, 0, -0.1, 0, -55, -85),
				["Right Leg"] = p(0, 0, 0, 1.23, 17.405, 1.498), ["Left Leg"] = p(0, 0, 0, -20.762, 18.007, -8.606),
			} },
			{ time = 0.3, poses = { -- image 9
				Torso = p(0, 0, 0, 5, -45.686, 0), Head = p(0, 0, 0, -2, 0, 0),
				["Right Arm"] = p(0.15, 0.2, 0.1, -10.912, -139.45, -146.684), ["Left Arm"] = p(-0.1, 0, -0.1, 0, -55.013, -86.412),
				["Right Leg"] = p(0, 0, 0, 1.243, 17.882, 1.458), ["Left Leg"] = p(0, 0, 0, -20.749, 18.5, -8.649),
			} },
			{ time = 0.333, poses = { -- image 10
				Torso = p(0, 0, 0, 5, -46, 0), Head = p(0, 0, 0, -2, 0, 0),
				["Right Arm"] = p(0.15, 0.2, 0.1, -6.979, -141.506, -144.976), ["Left Arm"] = p(-0.1, 0, -0.1, 0, -55, -87),
				["Right Leg"] = p(0, 0, 0, 1.249, 18.101, 1.44), ["Left Leg"] = p(0, 0, 0, -20.743, 18.726, -8.668),
			} },
			{ time = 0.367, poses = { -- image 11
				Torso = p(0, -0.01, 0, 2.308, -34.61, 0), Head = p(0, 0, 0, -0.923, 0, 0),
				["Right Arm"] = p(0.15, 0.184, -0.002, 1.782, -136.024, -140.666), ["Left Arm"] = p(-0.1, 0, -0.05, 0, -52.123, -74.563),
				["Right Leg"] = p(0, 0, 0, 3.729, 10.192, 2.59), ["Left Leg"] = p(0, 0, 0, -18.271, 10.354, -7.431),
			} },
			{ time = 0.4, poses = { -- image 12
				Torso = p(0, -0.03, 0, -2, -15, 0), Head = p(0, 0, 0, 0.8, 0, 0),
				["Right Arm"] = p(0.15, 0.15, -0.15, 13.257, -122.423, -130.408), ["Left Arm"] = p(-0.1, 0, 0, 0, -45, -55),
				["Right Leg"] = p(0, 0, 0, 7.996, -3.515, 2.877), ["Left Leg"] = p(0, 0, 0, -14.004, -3.467, -7.126),
			} },
			{ time = 0.433, poses = { -- image 13
				Torso = p(0, -0.054, 0, -5.208, 3.428, 0), Head = p(0, 0, 0, 2.083, 0, 0),
				["Right Arm"] = p(0.115, 0.075, -0.248, 23.526, -101.54, -112.2), ["Left Arm"] = p(-0.107, 0, 0, 0, -33.66, -34.972),
				["Right Leg"] = p(0, 0, 0, 10.993, -16.621, 1.504), ["Left Leg"] = p(0, 0, 0, -10.999, -16.05, -8.496),
			} },
			{ time = 0.467, poses = { -- image 14
				Torso = p(0, -0.08, 0, -8, 20, 0), Head = p(0, 0, 0, 3.2, 0, 0),
				["Right Arm"] = p(0.05, 0, -0.3, 26.27, -78.495, -91.244), ["Left Arm"] = p(-0.12, 0, 0, 0, 0, -20),
				["Right Leg"] = p(0, 0, 0, 13.045, -28.638, -0.846), ["Left Leg"] = p(0, 0, 0, -8.907, -27.18, -10.792),
			} },
			{ time = 0.5, poses = { -- image 15
				Torso = p(0, -0.104, 0, -10.45, 32.195, 0), Head = p(0, 0, 0, 4.18, 0, 0),
				["Right Arm"] = p(-0.033, -0.034, -0.28, 23.381, -63.199, -75.091), ["Left Arm"] = p(-0.138, 0, 0.044, 0, 43.997, -25.881),
				["Right Leg"] = p(0, 0, 0, 14.343, -37.671, -3.399), ["Left Leg"] = p(0, 0, 0, -7.526, -35.257, -13.253),
			} },
			{ time = 0.533, poses = { -- image 16
				Torso = p(0, -0.12, 0, -12, 40, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.1, -0.05, -0.25, 19.797, -54.438, -65.387), ["Left Arm"] = p(-0.15, 0, 0.1, 0, 60, -35),
				["Right Leg"] = p(0, 0, 0, 14.827, -43.503, -5.274), ["Left Leg"] = p(0, 0, 0, -6.955, -40.389, -15.057),
			} },
			{ time = 0.567, poses = { -- image 17
				Torso = p(0, -0.125, 0, -12.526, 43.569, 0), Head = p(0, 0, 0, 5.01, 0, 0),
				["Right Arm"] = p(-0.126, -0.05, -0.231, 16.959, -49.301, -59.134), ["Left Arm"] = p(-0.15, 0, 0.124, 0, 64.988, -37.627),
				["Right Leg"] = p(0, 0, 0, 14.826, -46.142, -6.047), ["Left Leg"] = p(0, 0, 0, -6.914, -42.74, -15.808),
			} },
			{ time = 0.6, poses = { -- image 18
				Torso = p(0, -0.129, 0, -12.874, 46.062, 0), Head = p(0, 0, 0, 5.15, 0, 0),
				["Right Arm"] = p(-0.143, -0.05, -0.214, 15.162, -46.488, -55.057), ["Left Arm"] = p(-0.15, 0, 0.143, 0, 68.589, -39.368),
				["Right Leg"] = p(0, 0, 0, 14.782, -47.981, -6.581), ["Left Leg"] = p(0, 0, 0, -6.926, -44.38, -16.33),
			} },
			{ time = 0.633, poses = { -- image 19
				Torso = p(0, -0.13, 0, -13, 47, 0), Head = p(0, 0, 0, 5.2, 0, 0),
				["Right Arm"] = p(-0.15, -0.05, -0.2, 14.111, -44.957, -53.598), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 70, -40),
				["Right Leg"] = p(0, 0, 0, 14.756, -48.671, -6.779), ["Left Leg"] = p(0, 0, 0, -6.94, -44.996, -16.524),
			} },
			{ time = 0.667, poses = { -- image 20
				Torso = p(0, -0.127, 0, -12.708, 46.875, 0), Head = p(0, 0, 0, 5.083, 0, 0),
				["Right Arm"] = p(-0.142, -0.05, -0.189, 13.735, -44.433, -53.102), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 69.586, -40.028),
				["Right Leg"] = p(0, 0, 0, 14.578, -48.525, -6.54), ["Left Leg"] = p(0, 0, 0, -7.132, -44.938, -16.303),
			} },
			{ time = 0.7, poses = { -- image 21
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.733, poses = { -- image 22
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.767, poses = { -- image 23
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.8, poses = { -- image 24
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.833, poses = { -- image 25
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.867, poses = { -- image 26
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.9, poses = { -- image 27
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
		},
	},
	-- Coup 2 : images 28 à 54 (30 par seconde).
	{
		name = "swing2",
		length = 0.867,
		trail = { 0.3, 0.533 },
		keys = {
			{ time = 0, poses = { -- image 28
				Torso = p(0, -0.12, 0, -12, 46, 0), Head = p(0, 0, 0, 4.8, 0, 0),
				["Right Arm"] = p(-0.12, -0.05, -0.18, 13.54, -44.169, -52.858), ["Left Arm"] = p(-0.15, 0, 0.15, 0, 68, -40),
				["Right Leg"] = p(0, 0, 0, 14.203, -47.769, -5.905), ["Left Leg"] = p(0, 0, 0, -7.544, -44.416, -15.706),
			} },
			{ time = 0.033, poses = { -- image 29
				Torso = p(0, -0.092, 0, -7.388, 55.7, 0), Head = p(0, 0, 0, 2.955, 0, 0),
				["Right Arm"] = p(-0.087, 0.005, -0.227, 1.586, -9.014, -39.697), ["Left Arm"] = p(-0.15, 0, 0.095, 0, 41.906, -40.909),
				["Right Leg"] = p(0, 0, 0, 10.407, -53.847, -2.992), ["Left Leg"] = p(0, 0, 0, -11.475, -51.56, -13.014),
			} },
			{ time = 0.067, poses = { -- image 30
				Torso = p(0, -0.068, 0, -3.34, 64.241, 0), Head = p(0, 0, 0, 1.336, 0, 0),
				["Right Arm"] = p(-0.058, 0.054, -0.268, -5, 20, -22.878), ["Left Arm"] = p(-0.15, 0, 0.046, 0, 18.343, -47.467),
				["Right Leg"] = p(0, 0, 0, 7.714, -59.314, 0.112), ["Left Leg"] = p(0, 0, 0, -14.258, -58.198, -9.953),
			} },
			{ time = 0.1, poses = { -- image 31
				Torso = p(0, -0.048, 0, 0.082, 71.532, 0), Head = p(0, 0, 0, -0.033, 0, 0),
				["Right Arm"] = p(-0.034, 0.094, -0.302, 4.418, 47.712, 28.29), ["Left Arm"] = p(-0.15, 0, 0.006, 0, 2.852, -55.901),
				["Right Leg"] = p(0, 0, 0, 5.964, -64.065, 3.074), ["Left Leg"] = p(0, 0, 0, -16.036, -64.093, -6.923),
			} },
			{ time = 0.133, poses = { -- image 32
				Torso = p(0, -0.033, 0, 2.819, 77.482, 0), Head = p(0, 0, 0, -1.128, 0, 0),
				["Right Arm"] = p(-0.016, 0.124, -0.328, 0, 80, 82.249), ["Left Arm"] = p(-0.15, 0, -0.024, 0, -6.373, -62.85),
				["Right Leg"] = p(0, 0, 0, 4.949, -67.987, 5.628), ["Left Leg"] = p(0, 0, 0, -17.028, -69.016, -4.262),
			} },
			{ time = 0.167, poses = { -- image 33
				Torso = p(0, -0.023, 0, 4.812, 82.002, 0), Head = p(0, 0, 0, -1.925, 0, 0),
				["Right Arm"] = p(-0.004, 0.143, -0.344, -4.44, 104.95, 99.979), ["Left Arm"] = p(-0.15, 0, -0.043, 0, -11.844, -67.497),
				["Right Leg"] = p(0, 0, 0, 4.448, -70.984, 7.574), ["Left Leg"] = p(0, 0, 0, -17.481, -72.779, -2.219),
			} },
			{ time = 0.2, poses = { -- image 34
				Torso = p(0, -0.02, 0, 6, 85, 0), Head = p(0, 0, 0, -2.4, 0, 0),
				["Right Arm"] = p(0, 0.15, -0.35, 0, 122.2, 100), ["Left Arm"] = p(-0.15, 0, -0.05, 0, -15, -70),
				["Right Leg"] = p(0, 0, 0, 4.269, -72.983, 8.768), ["Left Leg"] = p(0, 0, 0, -17.618, -75.247, -0.964),
			} },
			{ time = 0.233, poses = { -- image 35
				Torso = p(0, -0.02, 0, 6.691, 87.052, 0), Head = p(0, 0, 0, -2.677, 0, 0),
				["Right Arm"] = p(0, 0.15, -0.35, 1.384, 126.176, 99.689), ["Left Arm"] = p(-0.15, 0, -0.05, 0, -17.053, -71.388),
				["Right Leg"] = p(0, 0, 0, 4.226, -74.358, 9.478), ["Left Leg"] = p(0, 0, 0, -17.63, -76.9, -0.22),
			} },
			{ time = 0.267, poses = { -- image 36
				Torso = p(0, -0.02, 0, 7, 88, 0), Head = p(0, 0, 0, -2.8, 0, 0),
				["Right Arm"] = p(0, 0.15, -0.35, 0, 120, 100), ["Left Arm"] = p(-0.15, 0, -0.05, 0, -18, -72),
				["Right Leg"] = p(0, 0, 0, 4.221, -74.994, 9.798), ["Left Leg"] = p(0, 0, 0, -17.621, -77.66, 0.114),
			} },
			{ time = 0.3, poses = { -- image 37
				Torso = p(0, -0.049, 0, 2.81, 74.398, 0), Head = p(0, 0, 0, -1.124, 0, 0),
				["Right Arm"] = p(0.019, 0.131, -0.325, -0.354, 108.264, 100.14), ["Left Arm"] = p(-0.15, 0, -0.031, 0, -10.444, -61.937),
				["Right Leg"] = p(0, 0, 0, 4.855, -65.835, 5.577), ["Left Leg"] = p(0, 0, 0, -17.122, -66.845, -4.313),
			} },
			{ time = 0.333, poses = { -- image 38
				Torso = p(0, -0.1, 0, -4, 50, 0), Head = p(0, 0, 0, 1.6, 0, 0),
				["Right Arm"] = p(0.05, 0.1, -0.3, 0, 92.5, 100), ["Left Arm"] = p(-0.15, 0, 0, 0, 5, -50),
				["Right Leg"] = p(0, 0, 0, 8.615, -49.388, -0.052), ["Left Leg"] = p(0, 0, 0, -13.354, -48.214, -10.102),
			} },
			{ time = 0.367, poses = { -- image 39
				Torso = p(0, -0.153, 0, -9.595, 25.158, 0), Head = p(0, 0, 0, 3.838, 0, 0),
				["Right Arm"] = p(0.073, 0.075, -0.3, 0.079, 73.725, 99.936), ["Left Arm"] = p(-0.162, 0, 0.024, 0, 19.819, -46.181),
				["Right Leg"] = p(0, 0, 0, 14.137, -32.517, -2.169), ["Left Leg"] = p(0, 0, 0, -7.777, -30.565, -12.059),
			} },
			{ time = 0.4, poses = { -- image 40
				Torso = p(0, -0.2, 0, -14, 0, 0), Head = p(0, 0, 0, 5.6, 0, 0),
				["Right Arm"] = p(0.1, 0.05, -0.3, 0, 54, 100), ["Left Arm"] = p(-0.18, 0, 0.05, 0, 35, -45),
				["Right Leg"] = p(0, 0, 0, 19.565, -14.794, -0.561), ["Left Leg"] = p(0, 0, 0, -2.396, -13.459, -10.358),
			} },
			{ time = 0.433, poses = { -- image 41
				Torso = p(0, -0.231, 0, -16.5, -23.847, 0), Head = p(0, 0, 0, 6.6, 0, 0),
				["Right Arm"] = p(0.156, 0.019, -0.258, -0.016, 35.647, 100.025), ["Left Arm"] = p(-0.193, 0, 0.089, 0, 50.146, -47.196),
				["Right Leg"] = p(0, 0, 0, 22.481, 2.898, 3.827), ["Left Leg"] = p(0, 0, 0, 0.483, 2.588, -6.235),
			} },
			{ time = 0.467, poses = { -- image 42
				Torso = p(0, -0.25, 0, -18, -40, 0), Head = p(0, 0, 0, 7.2, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.2, 0, 21, 100), ["Left Arm"] = p(-0.2, 0, 0.12, 0, 60, -50),
				["Right Leg"] = p(0, 0, 0, 23.429, 15.202, 7.673), ["Left Leg"] = p(0, 0, 0, 1.494, 13.452, -2.711),
			} },
			{ time = 0.5, poses = { -- image 43
				Torso = p(0, -0.258, 0, -18.795, -46.189, 0), Head = p(0, 0, 0, 7.518, 0, 0),
				["Right Arm"] = p(0.209, 0, -0.171, 0.006, 11.743, 99.983), ["Left Arm"] = p(-0.2, 0, 0.132, 0, 64.037, -50.783),
				["Right Leg"] = p(0, 0, 0, 23.773, 19.987, 9.357), ["Left Leg"] = p(0, 0, 0, 1.893, 17.608, -1.181),
			} },
			{ time = 0.533, poses = { -- image 44
				Torso = p(0, -0.265, 0, -19.429, -50.918, 0), Head = p(0, 0, 0, 7.771, 0, 0),
				["Right Arm"] = p(0.215, 0, -0.145, 0.005, 6.955, 99.984), ["Left Arm"] = p(-0.2, 0, 0.142, 0, 67.195, -51.423),
				["Right Leg"] = p(0, 0, 0, 23.958, 23.664, 10.715), ["Left Leg"] = p(0, 0, 0, 2.136, 20.779, 0.052),
			} },
			{ time = 0.567, poses = { -- image 45
				Torso = p(0, -0.269, 0, -19.848, -53.938, 0), Head = p(0, 0, 0, 7.939, 0, 0),
				["Right Arm"] = p(0.219, 0, -0.127, 0.002, 5.065, 99.992), ["Left Arm"] = p(-0.2, 0, 0.148, 0, 69.258, -51.849),
				["Right Leg"] = p(0, 0, 0, 24.04, 26.021, 11.614), ["Left Leg"] = p(0, 0, 0, 2.261, 22.802, 0.868),
			} },
			{ time = 0.6, poses = { -- image 46
				Torso = p(0, -0.27, 0, -20, -55, 0), Head = p(0, 0, 0, 8, 0, 0),
				["Right Arm"] = p(0.22, 0, -0.12, 0, 4.5, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 70, -52),
				["Right Leg"] = p(0, 0, 0, 24.063, 26.851, 11.936), ["Left Leg"] = p(0, 0, 0, 2.301, 23.513, 1.161),
			} },
			{ time = 0.633, poses = { -- image 47
				Torso = p(0, -0.267, 0, -19.708, -54.875, 0), Head = p(0, 0, 0, 7.883, 0, 0),
				["Right Arm"] = p(0.214, 0, -0.12, 0, 3.981, 100.001), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 69.535, -52.02),
				["Right Leg"] = p(0, 0, 0, 23.816, 26.699, 11.763), ["Left Leg"] = p(0, 0, 0, 2.046, 23.425, 1.017),
			} },
			{ time = 0.667, poses = { -- image 48
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.7, poses = { -- image 49
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.733, poses = { -- image 50
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.767, poses = { -- image 51
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.8, poses = { -- image 52
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.833, poses = { -- image 53
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
			{ time = 0.867, poses = { -- image 54
				Torso = p(0, -0.26, 0, -19, -54, 0), Head = p(0, 0, 0, 7.6, 0, 0),
				["Right Arm"] = p(0.2, 0, -0.12, 0, 3.4, 100), ["Left Arm"] = p(-0.2, 0, 0.15, 0, 68, -52),
				["Right Leg"] = p(0, 0, 0, 23.271, 25.905, 11.222), ["Left Leg"] = p(0, 0, 0, 1.474, 22.833, 0.552),
			} },
		},
	},
	-- Garde : image 0, tenue.
	{
		name = "stance",
		looped = true,
		priority = "Idle",
		keys = {
			{ time = 0, poses = { -- image 0
				Torso = p(0, 0, 0, 0, -20, 0), Head = p(0, 0, 0, 0, 0, 0),
				["Right Arm"] = p(0, 0, 0, -25, 0, 6.28), ["Left Arm"] = p(-0.05, 0, 0, 0, 0, -2.083),
				["Right Leg"] = p(0, 0, 0, 6, 0, 3), ["Left Leg"] = p(0, 0, 0, -16, 0, -7),
			} },
			{ time = 1, poses = { -- image 0
				Torso = p(0, 0, 0, 0, -20, 0), Head = p(0, 0, 0, 0, 0, 0),
				["Right Arm"] = p(0, 0, 0, -25, 0, 6.28), ["Left Arm"] = p(-0.05, 0, 0, 0, 0, -2.083),
				["Right Leg"] = p(0, 0, 0, 6, 0, 3), ["Left Leg"] = p(0, 0, 0, -16, 0, -7),
			} },
		},
	},
}
SwordAnimations.CLIPS = CLIPS
local STANCE = #CLIPS -- la garde est la dernière entrée ; les coups viennent avant

local FADE_IN = 0.05
local FADE_OUT = 0.15

-- Rotation du C0 des Motor6D d'un R6 standard (pièce animée → rotation de son articulation).
local JOINT_ROTATION: { [string]: CFrame } = {
	Torso = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	Head = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	["Right Arm"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Right Leg"] = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Arm"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	["Left Leg"] = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
}
local LIMBS = { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

-- Pose écrite dans le repère du parent → Transform du Motor6D (ce que stocke une Pose).
function SwordAnimations.toTransform(part: string, pose: CFrame): CFrame
	local rotation = JOINT_ROTATION[part]
	return rotation:Inverse() * pose * rotation
end

local function newPose(name: string, cframe: CFrame, ease: string?): Pose
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cframe
	pose.EasingStyle = if ease then (Enum.PoseEasingStyle :: any)[ease] else Enum.PoseEasingStyle.Linear
	pose.EasingDirection = Enum.PoseEasingDirection.Out
	return pose
end

local function priorityOf(clip: Clip): Enum.AnimationPriority
	return if clip.priority == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
end

-- Construit la KeyframeSequence d'une animation (aussi utilisée pour la publier).
function SwordAnimations.buildSequence(index: number): KeyframeSequence
	local clip = CLIPS[index]
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = clip.name
	sequence.Loop = clip.looped == true
	sequence.Priority = priorityOf(clip)
	for _, key in clip.keys do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = key.time
		local root = newPose("HumanoidRootPart", CFrame.identity, key.ease)
		local torso = newPose("Torso", SwordAnimations.toTransform("Torso", key.poses.Torso), key.ease)
		for _, limb in LIMBS do
			newPose(limb, SwordAnimations.toTransform(limb, key.poses[limb]), key.ease).Parent = torso
		end
		torso.Parent = root
		root.Parent = keyframe
		keyframe.Parent = sequence
	end
	return sequence
end

-- ID à jouer pour un coup : publié, ou enregistré pour l'aperçu dans Studio, sinon nil.
local registeredIds: { [number]: string } = {}
local indexById: { [string]: number } = {} -- clé : normalizeId(id)

-- Un même ID peut arriver écrit « rbxassetid://123 » ou « …asset/?id=123 » : on garde le numéro.
local function normalizeId(id: string): string
	return string.match(id, "^rbxassetid://(%d+)$") or string.match(id, "[?&]id=(%d+)") or id
end

local function animationId(index: number): string?
	local published = (Animations.Combat :: { [string]: string })[CLIPS[index].name]
	if published and published ~= "" then
		return if string.find(published, "://") then published else "rbxassetid://" .. published
	end
	if not RunService:IsStudio() then
		return nil
	end
	if not registeredIds[index] then
		local ok, id = pcall(function()
			return KeyframeSequenceProvider:RegisterKeyframeSequence(SwordAnimations.buildSequence(index))
		end)
		if not ok then
			warn("[SwordAnimations] aperçu impossible :", id)
			return nil
		end
		registeredIds[index] = id
		indexById[normalizeId(id)] = index
	end
	return registeredIds[index]
end

-- Pistes déjà chargées, par Animator. On retire l'Animator quand il est détruit.
local loadedTracks: { [Animator]: { [number]: AnimationTrack } } = {}
local playingTrack: { [Animator]: AnimationTrack } = {}

local function getAnimator(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

-- Piste chargée (une fois par Animator) pour l'animation `index`, ou nil si aucune n'est disponible.
local function getTrack(animator: Animator, index: number): AnimationTrack?
	local tracks = loadedTracks[animator]
	if not tracks then
		tracks = {}
		loadedTracks[animator] = tracks
		animator.Destroying:Connect(function()
			loadedTracks[animator] = nil
			playingTrack[animator] = nil
		end)
	end
	local track = tracks[index]
	if not track then
		local id = animationId(index)
		if not id then
			return nil
		end
		local clip = CLIPS[index]
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		track = animator:LoadAnimation(animation)
		track.Priority = priorityOf(clip)
		track.Looped = clip.looped == true
		tracks[index] = track
	end
	return track
end

-- Joue le coup `index` sur le personnage. false = pas d'animation disponible (garder celle de Roblox).
function SwordAnimations.play(character: Model, index: number): boolean
	local swing = CLIPS[index]
	local animator = getAnimator(character)
	local track = swing and index ~= STANCE and animator and getTrack(animator, index)
	if not (animator and track) then
		return false
	end

	-- Deux coups de même priorité se mélangeraient : on coupe le précédent.
	local previous = playingTrack[animator]
	if previous and previous ~= track then
		previous:Stop(FADE_IN)
	end
	playingTrack[animator] = track
	track:Play(FADE_IN)
	local thisTrack = track
	task.delay(swing.length or 0, function()
		if playingTrack[animator] == thisTrack then
			thisTrack:Stop(FADE_OUT)
		end
	end)
	return true
end

-- Garde ------------------------------------------------------------------------------------

-- « toolnone » du script Animate : bras tendu à l'horizontale quand un outil est en main.
-- Même priorité (Idle) que la garde : on la coupe pour qu'elles ne se mélangent pas.
local ROBLOX_TOOL_NONE = "182393478"
local STANCE_FADE = 0.2
local stanceOn: { [Animator]: boolean } = {}
local stanceWatched: { [Animator]: boolean } = {}

local function stopToolNone(animator: Animator)
	for _, track in animator:GetPlayingAnimationTracks() do
		if normalizeId(track.Animation and track.Animation.AnimationId or "") == ROBLOX_TOOL_NONE then
			track:Stop(STANCE_FADE)
		end
	end
end

-- Met ou retire la garde (épée en main / rangée). Sans animation disponible : rien ne change.
function SwordAnimations.setStance(character: Model, on: boolean)
	local animator = getAnimator(character)
	local track = animator and getTrack(animator, STANCE)
	if not (animator and track) then
		return
	end
	local wasOn = stanceOn[animator] == true
	stanceOn[animator] = on
	if not on then
		track:Stop(STANCE_FADE)
		return
	end
	if not stanceWatched[animator] then
		stanceWatched[animator] = true
		animator.AnimationPlayed:Connect(function(played)
			if stanceOn[animator] and normalizeId(played.Animation and played.Animation.AnimationId or "") == ROBLOX_TOOL_NONE then
				played:Stop(STANCE_FADE)
			end
		end)
		animator.Destroying:Connect(function()
			stanceOn[animator] = nil
			stanceWatched[animator] = nil
		end)
	end
	stopToolNone(animator)
	-- Une piste en train de s'éteindre (fondu de Stop) compte encore comme « IsPlaying » :
	-- si la garde vient d'être retirée, on la relance quand même.
	if not (wasOn and track.IsPlaying) then
		track:Play(STANCE_FADE)
	end
end

-- Traînée ---------------------------------------------------------------------------------

-- Effets de la lame (croissant, vent, sol) : voir SlashEffects.

local function onAnimationPlayed(character: Model, track: AnimationTrack)
	local id = track.Animation and track.Animation.AnimationId
	local index = id and indexById[normalizeId(id)]
	if not index then
		return
	end
	local window = CLIPS[index].trail
	if not window then
		return -- la garde n'a pas de traînée
	end
	local speed = if track.Speed > 0 then track.Speed else 1
	task.delay(window[1] / speed, function()
		local tool = character:FindFirstChildOfClass("Tool")
		if tool and track.IsPlaying then
			-- Dernier coup du combo (juste avant la garde) : effets plus grands.
			SlashEffects.start(character, tool, (window[2] - window[1]) / speed, index == STANCE - 1)
		end
	end)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if animator and animator:IsA("Animator") then
		animator.AnimationPlayed:Connect(function(track)
			onAnimationPlayed(character, track)
		end)
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(watchCharacter, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

function SwordAnimations.init()
	-- Les ID publiés sont connus de tous les clients : la traînée suit aussi les autres joueurs.
	for index, clip in CLIPS do
		local published = (Animations.Combat :: { [string]: string })[clip.name]
		if published and published ~= "" then
			local id = animationId(index)
			if id then
				indexById[normalizeId(id)] = index
			end
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return SwordAnimations
