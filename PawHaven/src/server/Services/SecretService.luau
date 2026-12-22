--!strict
-- Hidden crystals: each one pays its reward once per player, finding all of them pays a bonus once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Secrets = require(ReplicatedStorage.Shared.Config.Secrets)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local InteractionService = require(script.Parent.InteractionService)
local NotifyService = require(script.Parent.NotifyService)

local SecretService = {}

local function grant(player: Player, reward: Secrets.Reward): string
	local RewardService = (require :: any)((script.Parent :: any).RewardService)
	return table.concat(RewardService.Grant(player, reward, "secret"), ", ")
end

function SecretService.Count(player: Player): (number, number)
	local data = DataService.Get(player)
	local found, total = 0, 0
	for id in Secrets.List do
		total += 1
		if data and data.Flags[Secrets.Flag(id)] then
			found += 1
		end
	end
	return found, total
end

local function collect(player: Player, id: string)
	local secret = Secrets.List[id]
	local data = DataService.Get(player)
	if not secret or not data then
		return
	end
	local flag = Secrets.Flag(id)
	if data.Flags[flag] then
		NotifyService.Send(player, "Diesen Kristall hast du schon gefunden.", "info")
		return
	end
	-- flags first: a failing reward can never be repeated
	data.Flags[flag] = true
	DataService.MarkDirty(player, "Flags", flag)
	local found, total = SecretService.Count(player)
	local complete = found == total and not data.Flags[Secrets.AllFlag]
	if complete then
		data.Flags[Secrets.AllFlag] = true
		DataService.MarkDirty(player, "Flags", Secrets.AllFlag)
	end

	local text = grant(player, secret.Reward)
	NotifyService.Send(player, `💎 {secret.Name} gefunden ({found}/{total})! {text}`, "reward")
	if complete then
		NotifyService.Send(player, `🏆 Alle Kristalle gefunden! Bonus: {grant(player, Secrets.AllReward)}`, "reward")
	end
	Net.FireClient(player, "World_SecretFound", id)
	Bus.Fire("SecretFound", player, { SecretId = id })
end

function SecretService.Init()
	InteractionService.Register("Secret", function(player, _, id)
		collect(player, id)
	end)
end

return SecretService
