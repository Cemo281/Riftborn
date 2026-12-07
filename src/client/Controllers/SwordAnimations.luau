--!strict
--[[
	SwordAnimations

	Les 3 coups du combo d'épée (R6), la garde (pose tenue quand l'épée est en main)
	et la traînée de la lame.

	- Coup publié (ID dans Data/Animations, section Combat) : chargé dans l'Animator du personnage,
	  donc vu par tous les joueurs.
	- ID "" : dans Studio, la séquence est construite ici et enregistrée pour un aperçu local ;
	  en jeu, play() renvoie false et le CombatController garde l'animation de Roblox.
	- Traînée : chaque client la crée sur l'arme de chaque personnage et l'allume quand l'Animator
	  de ce personnage joue un des coups. Les autres joueurs la voient donc aussi.

	Les poses sont écrites dans le repère de la pièce parente (le Torso pour les membres,
	la racine pour le Torso), en degrés, rotations appliquées Z puis X puis Y :
	- Torso : rx < 0 = penché en avant, ry > 0 = tourné à gauche, y < 0 = accroupi.
	- Bras : rx > 0 = levé vers l'avant (180 = au-dessus de la tête), rz = écarté sur le côté
	  (> 0 pour le bras droit, < 0 pour le gauche), ry = balayage horizontal (> 0 vers la gauche).
	- Jambes : rx > 0 = vers l'avant. Tête : ry > 0 = regarde à gauche.
	La lame de l'épée part du poing, perpendiculaire au bras.
	Les membres ont un petit décalage (x, y) : ils sont un peu décollés du corps, comme dans
	les animations R6 soignées. Garde et coups copiés de la vidéo de référence (combat/epee.mp4) :
	une clé par image de la vidéo, relevée sur un mannequin coloré. Chaque coup
	part de la pose où le précédent finit, comme dans la vidéo (le corps y fait des tours complets).
]]

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Data.Animations)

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

-- Rythme : celui de la vidéo ralenti 1,5 fois (une image = 0,05 s), pour qu'on voie bien chaque coup. Les poses tenues n'ont qu'une clé au début et à la fin.
local CLIPS: { Clip } = {
	-- Coup 1 (images 5 à 21) : taille en diagonale, le corps fait un tour complet et finit accroupi,
	-- dos et côté droit vers l'avant, lame basse. Pose tenue des images 17 à 21.
	{
		name = "swing1",
		length = 0.8,
		trail = { 0.05, 0.5 },
		keys = {
			{ time = 0, poses = { -- image 5
				Torso = p(0, -0.2, 0, -28, -35, -2), Head = p(0, 0.1, 0, -2, -4, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 46, -26, -6), ["Left Arm"] = p(-0.3, -0.1, 0, -5, 1, -9),
				["Right Leg"] = p(0.15, -0.1, 0, 20, 83, 23), ["Left Leg"] = p(-0.15, -0.1, 0, 36, -14, 11),
			} },
			{ time = 0.05, poses = { -- image 6
				Torso = p(0, -0.15, 0, -18, -50, -2), Head = p(0, 0.1, 0, -7, 0, -1),
				["Right Arm"] = p(0.3, -0.1, 0, 17, -5, 95), ["Left Arm"] = p(-0.3, -0.1, 0, 30, -5, -3),
				["Right Leg"] = p(0.15, -0.1, 0, 15, 93, 12), ["Left Leg"] = p(-0.15, -0.1, 0, 27, -2, 14),
			} },
			{ time = 0.1, poses = { -- image 7
				Torso = p(0, -0.15, 0, -18, -75, 2), Head = p(0, 0.1, 0, -2, 5, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 47, 37, 144), ["Left Arm"] = p(-0.3, -0.1, 0, 77, 39, 24),
				["Right Leg"] = p(0.15, -0.1, 0, 15, 119, 13), ["Left Leg"] = p(-0.15, -0.1, 0, 26, 24, 19),
			} },
			{ time = 0.15, poses = { -- image 8
				Torso = p(0, -0.12, 0, -16, -100, 0), Head = p(0, 0.1, 0, 1, 10, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 55, 140, -157), ["Left Arm"] = p(-0.3, -0.1, 0, 10, -56, -95),
				["Right Leg"] = p(0.15, -0.1, 0, 7, 141, 7), ["Left Leg"] = p(-0.15, -0.1, 0, 19, 50, 26),
			} },
			{ time = 0.2, poses = { -- image 9
				Torso = p(0, -0.12, 0, -16, -100, 0), Head = p(0, 0.1, 0, 1, 10, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 51, 134, -157), ["Left Arm"] = p(-0.3, -0.1, 0, 55, -76, -111),
				["Right Leg"] = p(0.15, -0.1, 0, 7, 141, 7), ["Left Leg"] = p(-0.15, -0.1, 0, 19, 50, 26),
			} },
			{ time = 0.25, poses = { -- image 10
				Torso = p(0, -0.1, 0, -10, -110, 0), Head = p(0, 0.1, 0, 9, 30, 5),
				["Right Arm"] = p(0.3, -0.1, 0, 61, -151, -118), ["Left Arm"] = p(-0.3, -0.1, 0, 8, -35, -81),
				["Right Leg"] = p(0.15, -0.1, 0, -8, 145, -9), ["Left Leg"] = p(-0.15, -0.1, 0, 6, 55, 8),
			} },
			{ time = 0.3, poses = { -- image 11
				Torso = p(0, -0.1, 0, -10, -110, 0), Head = p(0, 0.1, 0, 9, 30, 5),
				["Right Arm"] = p(0.3, -0.1, 0, 17, -161, -140), ["Left Arm"] = p(-0.3, -0.1, 0, 8, -35, -81),
				["Right Leg"] = p(0.15, -0.1, 0, -8, 145, -9), ["Left Leg"] = p(-0.15, -0.1, 0, 6, 55, 8),
			} },
			{ time = 0.35, poses = { -- image 12
				Torso = p(0, -0.15, 0, -11, 5, 5), Head = p(0, 0.1, 0, 2, -1, -1),
				["Right Arm"] = p(0.3, -0.1, 0, 23, 124, -169), ["Left Arm"] = p(-0.3, -0.1, 0, -29, -40, -37),
				["Right Leg"] = p(0.15, -0.1, 0, 28, 19, 14), ["Left Leg"] = p(-0.15, -0.1, 0, 3, 17, -17),
			} },
			{ time = 0.4, poses = { -- image 13
				Torso = p(0, -0.1, 0, -2, 29, -15), Head = p(0, 0.1, 0, 0, 6, 15),
				["Right Arm"] = p(0.3, -0.1, 0, -5, -84, -178), ["Left Arm"] = p(-0.3, -0.1, 0, 12, 3, -13),
				["Right Leg"] = p(0.15, -0.1, 0, 10, 12, 32), ["Left Leg"] = p(-0.15, -0.1, 0, 0, 6, 5),
			} },
			{ time = 0.45, poses = { -- image 14
				Torso = p(0, -0.45, 0, -25, 125, 0), Head = p(0, 0.1, 0, 5, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 16, -76, -89), ["Left Arm"] = p(-0.3, -0.1, 0, 58, 70, -92),
				["Right Leg"] = p(0.15, -0.1, 0, -1, 5, -9), ["Left Leg"] = p(-0.15, -0.1, 0, 46, -3, -8),
			} },
			{ time = 0.5, poses = { -- image 15
				Torso = p(0, -0.68, 0, -22, -166, 9), Head = p(0, 0.1, 0, 0, 11, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -2, -73, -20), ["Left Arm"] = p(-0.3, -0.1, 0, 15, -13, -164),
				["Right Leg"] = p(0.15, -0.1, 0, -40, -72, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 41, -3, 6),
			} },
			{ time = 0.55, poses = { -- image 16
				Torso = p(0, -0.76, 0, -24, -140, 12), Head = p(0, 0.1, 0, -1, 15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -8, -77, 7), ["Left Arm"] = p(-0.3, -0.1, 0, -11, -25, -169),
				["Right Leg"] = p(0.15, -0.1, 0, -47, -113, 15), ["Left Leg"] = p(-0.15, -0.1, 0, 39, -3, 12),
			} },
			{ time = 0.6, poses = { -- image 17
				Torso = p(0, -0.8, 0, -25, -129, 13), Head = p(0, 0.1, 0, -2, 17, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, -79, 18), ["Left Arm"] = p(-0.3, -0.1, 0, -22, -30, -170),
				["Right Leg"] = p(0.15, -0.1, 0, -47, -131, 24), ["Left Leg"] = p(-0.15, -0.1, 0, 38, -3, 14),
			} },
			{ time = 0.8, poses = { -- image 21
				Torso = p(0, -0.8, 0, -25, -129, 13), Head = p(0, 0.1, 0, -2, 17, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, -79, 18), ["Left Arm"] = p(-0.3, -0.1, 0, -22, -30, -170),
				["Right Leg"] = p(0.15, -0.1, 0, -47, -131, 24), ["Left Leg"] = p(-0.15, -0.1, 0, 38, -3, 14),
			} },
		},
	},
	-- Coup 2 (images 22 à 37) : remontée de la lame derrière le dos puis taille de revers,
	-- fin face à l'avant, bras tendu sur le côté. Pose tenue des images 34 à 36.
	{
		name = "swing2",
		length = 0.75,
		trail = { 0.05, 0.45 },
		keys = {
			{ time = 0, poses = { -- image 22
				Torso = p(0, -0.8, 0, -25, -129, 13), Head = p(0, 0.1, 0, -2, 17, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 8, -90, 37), ["Left Arm"] = p(-0.3, -0.1, 0, -22, -30, -170),
				["Right Leg"] = p(0.15, -0.1, 0, -47, -131, 24), ["Left Leg"] = p(-0.15, -0.1, 0, 38, -3, 14),
			} },
			{ time = 0.05, poses = { -- image 23
				Torso = p(0, -0.65, 0, -55, 155, 4), Head = p(0, 0.1, 0, -5, -9, 1),
				["Right Arm"] = p(0.3, -0.1, 0, 77, -32, -64), ["Left Arm"] = p(-0.3, -0.1, 0, 44, 19, -87),
				["Right Leg"] = p(0.15, -0.1, 0, 8, -55, -13), ["Left Leg"] = p(-0.15, -0.1, 0, 18, 96, 84),
			} },
			{ time = 0.1, poses = { -- image 24
				Torso = p(0, -0.6, 0, -31, -150, 17), Head = p(0, 0.1, 0, -24, -46, -39),
				["Right Arm"] = p(0.3, -0.1, 0, 33, -77, -74), ["Left Arm"] = p(-0.3, -0.1, 0, 13, -28, -133),
				["Right Leg"] = p(0.15, -0.1, 0, -46, -102, 6), ["Left Leg"] = p(-0.15, -0.1, 0, 48, 21, 24),
			} },
			{ time = 0.15, poses = { -- image 25
				Torso = p(0, -0.5, 0, -14, -145, 14), Head = p(0, 0.1, 0, 7, -3, -7),
				["Right Arm"] = p(0.3, -0.1, 0, 67, 103, 137), ["Left Arm"] = p(-0.3, -0.1, 0, 4, -11, -142),
				["Right Leg"] = p(0.15, -0.1, 0, -39, -117, 29), ["Left Leg"] = p(-0.15, -0.1, 0, 31, 16, 18),
			} },
			{ time = 0.2, poses = { -- image 26
				Torso = p(0, -0.5, 0, -14, -145, 14), Head = p(0, 0.1, 0, 7, -3, -7),
				["Right Arm"] = p(0.3, -0.1, 0, 59, 80, 106), ["Left Arm"] = p(-0.3, -0.1, 0, 4, -11, -142),
				["Right Leg"] = p(0.15, -0.1, 0, -39, -117, 29), ["Left Leg"] = p(-0.15, -0.1, 0, 31, 16, 18),
			} },
			{ time = 0.25, poses = { -- image 27
				Torso = p(0, -0.5, 0, -14, -145, 14), Head = p(0, 0.1, 0, 7, -3, -7),
				["Right Arm"] = p(0.3, -0.1, 0, 17, 97, 103), ["Left Arm"] = p(-0.3, -0.1, 0, 4, -11, -142),
				["Right Leg"] = p(0.15, -0.1, 0, -39, -117, 29), ["Left Leg"] = p(-0.15, -0.1, 0, 31, 16, 18),
			} },
			{ time = 0.3, poses = { -- image 28
				Torso = p(0, -0.5, 0, -14, -145, 14), Head = p(0, 0.1, 0, 7, -3, -7),
				["Right Arm"] = p(0.3, -0.1, 0, -22, 115, 88), ["Left Arm"] = p(-0.3, -0.1, 0, 4, -11, -142),
				["Right Leg"] = p(0.15, -0.1, 0, -39, -117, 29), ["Left Leg"] = p(-0.15, -0.1, 0, 31, 16, 18),
			} },
			{ time = 0.35, poses = { -- image 29
				Torso = p(0, -0.3, 0, -8, 140, -2), Head = p(0, 0.1, 0, 8, -15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -1, 64, 103), ["Left Arm"] = p(-0.3, -0.1, 0, -24, -38, 38),
				["Right Leg"] = p(0.15, -0.1, 0, 18, -15, 0), ["Left Leg"] = p(-0.15, -0.1, 0, -4, -15, 0),
			} },
			{ time = 0.4, poses = { -- image 30
				Torso = p(0, -0.4, 0, 0, 33, -10), Head = p(0, 0.1, 0, -5, 1, 10),
				["Right Arm"] = p(0.3, -0.1, 0, -45, 2, 90), ["Left Arm"] = p(-0.3, -0.1, 0, 0, 2, -100),
				["Right Leg"] = p(0.15, -0.1, 0, 0, 2, 25), ["Left Leg"] = p(-0.15, -0.1, 0, 0, 2, 0),
			} },
			{ time = 0.45, poses = { -- image 31
				Torso = p(0, -0.4, 0, -10, 25, 2), Head = p(0, 0.1, 0, 9, -15, -4),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -116, -88), ["Left Arm"] = p(-0.3, -0.1, 0, 10, 10, -100),
				["Right Leg"] = p(0.15, -0.1, 0, 20, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 2, 3, -20),
			} },
			{ time = 0.5, poses = { -- image 32
				Torso = p(0, -0.42, 0, -9, 15, 1), Head = p(0, 0.1, 0, 9, -9, -2),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -116, -85), ["Left Arm"] = p(-0.3, -0.1, 0, 10, -9, -78),
				["Right Leg"] = p(0.15, -0.1, 0, 19, 0, 1), ["Left Leg"] = p(-0.15, -0.1, 0, -2, 3, -16),
			} },
			{ time = 0.55, poses = { -- image 33
				Torso = p(0, -0.44, 0, -8, 6, 1), Head = p(0, 0.1, 0, 8, -4, -1),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -115, -83), ["Left Arm"] = p(-0.3, -0.1, 0, 15, -25, -60),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 2), ["Left Leg"] = p(-0.15, -0.1, 0, -5, 2, -12),
			} },
			{ time = 0.6, poses = { -- image 34
				Torso = p(0, -0.45, 0, -8, 0, 0), Head = p(0, 0.1, 0, 8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -115, -81), ["Left Arm"] = p(-0.3, -0.1, 0, 22, -35, -48),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 2), ["Left Leg"] = p(-0.15, -0.1, 0, -7, 2, -9),
			} },
			{ time = 0.7, poses = { -- image 36
				Torso = p(0, -0.45, 0, -8, 0, 0), Head = p(0, 0.1, 0, 8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -34, -115, -81), ["Left Arm"] = p(-0.3, -0.1, 0, 22, -35, -48),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 2), ["Left Leg"] = p(-0.15, -0.1, 0, -7, 2, -9),
			} },
			{ time = 0.75, poses = { -- image 37
				Torso = p(0, -0.42, 0, -12, -11, -2), Head = p(0, 0.1, 0, 6, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -18, -96, -110), ["Left Arm"] = p(-0.3, -0.1, 0, 28, -31, -44),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, -1, 2, -11),
			} },
		},
	},
	-- Coup 3 (images 38 à 56) : lame levée à la verticale, coup horizontal, puis demi-tour
	-- et fin accroupi de dos. Pose tenue des images 49 à 56.
	{
		name = "swing3",
		length = 0.9,
		trail = { 0.1, 0.55 },
		keys = {
			{ time = 0, poses = { -- image 38
				Torso = p(0, -0.38, 0, -19, -27, -3), Head = p(0, 0.1, 0, 4, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 19, -32, -158), ["Left Arm"] = p(-0.3, -0.1, 0, 37, -25, -37),
				["Right Leg"] = p(0.15, -0.1, 0, 17, 1, -2), ["Left Leg"] = p(-0.15, -0.1, 0, 9, 3, -14),
			} },
			{ time = 0.05, poses = { -- image 39
				Torso = p(0, -0.33, 0, -26, -43, -2), Head = p(0, 0.1, 0, 2, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 77, -20, -169), ["Left Arm"] = p(-0.3, -0.1, 0, 45, -16, -28),
				["Right Leg"] = p(0.15, -0.1, 0, 17, 2, -4), ["Left Leg"] = p(-0.15, -0.1, 0, 19, 2, -17),
			} },
			{ time = 0.1, poses = { -- image 40
				Torso = p(0, -0.3, 0, -30, -55, 0), Head = p(0, 0.1, 0, 0, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 60, -138, 126), ["Left Arm"] = p(-0.3, -0.1, 0, 49, -8, -20),
				["Right Leg"] = p(0.15, -0.1, 0, 17, 2, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 25, 2, -19),
			} },
			{ time = 0.15, poses = { -- image 41
				Torso = p(0, -0.27, 0, -19, -55, 0), Head = p(0, 0.1, 0, -2, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 36, -146, 143), ["Left Arm"] = p(-0.3, -0.1, 0, 47, -47, -60),
				["Right Leg"] = p(0.15, -0.1, 0, 4, 2, -4), ["Left Leg"] = p(-0.15, -0.1, 0, 20, 2, -13),
			} },
			{ time = 0.2, poses = { -- image 42
				Torso = p(0, -0.24, 0, -7, -55, 0), Head = p(0, 0.1, 0, -5, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 15, -158, 159), ["Left Arm"] = p(-0.3, -0.1, 0, 31, -73, -88),
				["Right Leg"] = p(0.15, -0.1, 0, -9, 1, -3), ["Left Leg"] = p(-0.15, -0.1, 0, 14, 2, -7),
			} },
			{ time = 0.25, poses = { -- image 43
				Torso = p(0, -0.22, 0, 2, -55, 0), Head = p(0, 0.1, 0, -7, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 1, -173, 176), ["Left Arm"] = p(-0.3, -0.1, 0, 12, -85, -101),
				["Right Leg"] = p(0.15, -0.1, 0, -20, 1, -1), ["Left Leg"] = p(-0.15, -0.1, 0, 10, 1, -3),
			} },
			{ time = 0.3, poses = { -- image 44
				Torso = p(0, -0.2, 0, 8, -55, 0), Head = p(0, 0.1, 0, -8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -5, 177, -173), ["Left Arm"] = p(-0.3, -0.1, 0, 0, -90, -107),
				["Right Leg"] = p(0.15, -0.1, 0, -26, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 7, 0, 0),
			} },
			{ time = 0.4, poses = { -- image 46
				Torso = p(0, -0.2, 0, 8, -55, 0), Head = p(0, 0.1, 0, -8, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -5, 177, -173), ["Left Arm"] = p(-0.3, -0.1, 0, 0, -90, -107),
				["Right Leg"] = p(0.15, -0.1, 0, -26, 0, 0), ["Left Leg"] = p(-0.15, -0.1, 0, 7, 0, 0),
			} },
			{ time = 0.45, poses = { -- image 47
				Torso = p(0, -0.3, 0, 4, 35, 3), Head = p(0, 0.1, 0, -4, 0, -3),
				["Right Arm"] = p(0.3, -0.1, 0, -4, 0, 92), ["Left Arm"] = p(-0.3, -0.1, 0, 18, -16, -36),
				["Right Leg"] = p(0.15, -0.1, 0, 4, -1, -3), ["Left Leg"] = p(-0.15, -0.1, 0, -9, 1, -14),
			} },
			{ time = 0.5, poses = { -- image 48
				Torso = p(0, -0.5, 0, -10, 65, -1), Head = p(0, 0.1, 0, 5, 0, 0),
				["Right Arm"] = p(0.3, -0.1, 0, 47, 148, -109), ["Left Arm"] = p(-0.3, -0.1, 0, 17, -9, -50),
				["Right Leg"] = p(0.15, -0.1, 0, 18, 2, 14), ["Left Leg"] = p(-0.15, -0.1, 0, 12, 0, -19),
			} },
			{ time = 0.55, poses = { -- image 49
				Torso = p(0, -0.8, 0, -19, -143, 17), Head = p(0, 0.1, 0, 7, -6, -7),
				["Right Arm"] = p(0.3, -0.1, 0, -6, -71, 32), ["Left Arm"] = p(-0.3, -0.1, 0, 7, -16, -141),
				["Right Leg"] = p(0.15, -0.1, 0, 21, -96, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 36, -21, -36),
			} },
			{ time = 0.9, poses = { -- image 56
				Torso = p(0, -0.8, 0, -19, -143, 17), Head = p(0, 0.1, 0, 7, -6, -7),
				["Right Arm"] = p(0.3, -0.1, 0, -6, -71, 32), ["Left Arm"] = p(-0.3, -0.1, 0, 7, -16, -141),
				["Right Leg"] = p(0.15, -0.1, 0, 21, -96, -6), ["Left Leg"] = p(-0.15, -0.1, 0, 36, -21, -36),
			} },
		},
	},
	-- Garde (image 0 de la vidéo) : debout, jambes écartées, torse de trois quarts, bras gauche
	-- devant, bras droit un peu en arrière, la lame basse sur le côté. Les membres sont un peu
	-- décollés du corps (comme dans les animations R6 soignées). Respiration lente (2 s).
	{
		name = "stance",
		looped = true,
		priority = "Idle",
		keys = {
			{ time = 0, poses = {
				Torso = p(0, -0.15, 0, -8, -25, 0), Head = p(0, 0.1, 0, 0, 15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, 20, 8), ["Left Arm"] = p(-0.3, -0.1, 0, 8, 45, -5),
				["Right Leg"] = p(0.15, 0, 0, 20, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -8, 45, -3),
			} },
			{ time = 1, poses = {
				Torso = p(0, -0.18, 0, -10, -25, 0), Head = p(0, 0.1, 0, -2, 15, 0),
				["Right Arm"] = p(0.32, -0.1, 0, -12, 20, 10), ["Left Arm"] = p(-0.32, -0.1, 0, 10, 45, -7),
				["Right Leg"] = p(0.15, 0, 0, 21, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -7, 45, -3),
			} },
			{ time = 2, poses = {
				Torso = p(0, -0.15, 0, -8, -25, 0), Head = p(0, 0.1, 0, 0, 15, 0),
				["Right Arm"] = p(0.3, -0.1, 0, -10, 20, 8), ["Left Arm"] = p(-0.3, -0.1, 0, 8, 45, -5),
				["Right Leg"] = p(0.15, 0, 0, 20, -30, 3), ["Left Leg"] = p(-0.15, 0, 0, -8, 45, -3),
			} },
		},
	},
}
SwordAnimations.CLIPS = CLIPS
local STANCE = #CLIPS -- la garde est la dernière entrée ; les coups sont 1, 2, 3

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

local TRAIL_NAME = "SwordTrail"

-- Crée (une fois) la traînée le long de la lame : l'axe le plus long de la poignée « Handle »,
-- de la garde jusqu'à la pointe (côté +).
local function getTrail(tool: Tool): Trail?
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return nil
	end
	local existing = handle:FindFirstChild(TRAIL_NAME)
	if existing and existing:IsA("Trail") then
		return existing
	end

	local size = handle.Size
	local axis = if size.Z >= size.X and size.Z >= size.Y
		then Vector3.zAxis
		elseif size.Y >= size.X then Vector3.yAxis
		else Vector3.xAxis
	local length = size:Dot(axis)
	local base = Instance.new("Attachment")
	base.Name = TRAIL_NAME .. "Base"
	base.Position = axis * (-length * 0.15)
	base.Parent = handle
	local tip = Instance.new("Attachment")
	tip.Name = TRAIL_NAME .. "Tip"
	tip.Position = axis * (length * 0.5)
	tip.Parent = handle

	local trail = Instance.new("Trail")
	trail.Name = TRAIL_NAME
	trail.Attachment0 = base
	trail.Attachment1 = tip
	trail.Color = ColorSequence.new(Color3.fromRGB(150, 80, 255), Color3.fromRGB(45, 10, 90))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 0.18
	trail.MinLength = 0
	trail.LightEmission = 0.4
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = handle
	return trail
end

local function onAnimationPlayed(character: Model, track: AnimationTrack)
	local id = track.Animation and track.Animation.AnimationId
	local index = id and indexById[normalizeId(id)]
	if not index then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local trail = tool and getTrail(tool)
	if not trail then
		return
	end
	local window = CLIPS[index].trail
	if not window then
		return -- la garde n'a pas de traînée
	end
	local speed = if track.Speed > 0 then track.Speed else 1
	task.delay(window[1] / speed, function()
		if track.IsPlaying then
			trail.Enabled = true
			task.delay((window[2] - window[1]) / speed, function()
				trail.Enabled = false
			end)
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
