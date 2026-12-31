--!strict
--[[
	InputActions

	Touches de l'interface avec l'Input Action System de Roblox (InputContext, InputAction) :
	une seule action par fonction, avec une touche clavier et un bouton de manette.
	Le toucher passe par les boutons à l'écran (Activated).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InputActions = {}

local context: InputContext? = nil

local function getContext(): InputContext
	if context then
		return context
	end
	local created = Instance.new("InputContext")
	created.Name = "InterfaceContext"
	created.Parent = ReplicatedStorage
	context = created
	return created
end

-- Appelle `onPressed` à chaque appui sur une des touches, sauf pendant l'écriture d'un message.
function InputActions.bind(name: string, keys: { Enum.KeyCode }, onPressed: () -> ())
	local action = Instance.new("InputAction")
	action.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			onPressed()
		end
	end)
	action.Parent = getContext()
end

return InputActions
