--!strict
--[[
	RateLimit

	Limite le nombre de demandes qu'un joueur peut envoyer par seconde, pour se protéger du spam et de la triche.
]]

local Players = game:GetService("Players")

export type Limiter = {
	tryUse: (self: Limiter, player: Player, interval: number) -> boolean,
}

local RateLimit = {}

-- Crée un limiteur : il retient, pour chaque joueur, l'heure de sa dernière demande acceptée.
function RateLimit.new(): Limiter
	local lastUse: { [Player]: number } = {}

	-- On oublie le joueur quand il quitte, sinon la table grossit sans fin.
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)

	local limiter = {}

	-- Renvoie true si au moins `interval` secondes sont passées depuis la dernière demande acceptée.
	function limiter.tryUse(_self: Limiter, player: Player, interval: number): boolean
		local now = os.clock()
		local last = lastUse[player]
		if last and now - last < interval then
			return false
		end
		lastUse[player] = now
		return true
	end

	return limiter :: Limiter
end

return RateLimit
