--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)

local NotifyService = {}

export type Kind = "info" | "success" | "error" | "reward"

function NotifyService.Send(player: Player, text: string, kind: Kind?)
	Net.FireClient(player, "Notify", text, kind or "info")
end

function NotifyService.OpenMenu(player: Player, menuName: string, args: any?)
	Net.FireClient(player, "Menu_Open", menuName, args)
end

return NotifyService
