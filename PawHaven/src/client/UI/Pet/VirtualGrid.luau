--!strict
--[[
	Scrolling grid that only keeps the cards near the visible area alive, so 500 pets with 3D previews
	stay fluid. Cards are created a few per frame, moved when the order changes and rebuilt only when
	their signature changes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local UIKit = require(script.Parent.Parent.UIKit)

local BUILDS_PER_FRAME = 4
local PADDING = 6 -- top padding of UIKit.Scroll

export type Options = {
	Parent: Instance,
	Position: UDim2?,
	Size: Vector2, -- visible area in design pixels
	Cell: Vector2,
	Gap: number?,
	Key: (item: any) -> string,
	Signature: (item: any) -> string,
	Build: (item: any, props: { [string]: any }) -> GuiObject,
}

type Slot = { Gui: GuiObject, Signature: string }

export type Grid = {
	Frame: ScrollingFrame,
	SetItems: (items: { any }) -> (),
	ScrollToTop: () -> (),
	Columns: number,
}

local VirtualGrid = {}

function VirtualGrid.new(maid: Maid.Maid, options: Options): Grid
	local gap = options.Gap or 10
	local cell, view = options.Cell, options.Size
	local columns = math.max(1, math.floor((view.X - 20 + gap) / (cell.X + gap)))
	local rowHeight = cell.Y + gap
	local frame = UIKit.Scroll({
		Name = "Grid",
		Position = options.Position or UDim2.new(),
		Size = UDim2.fromOffset(view.X, view.Y),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Parent = options.Parent,
	})
	local items: { any } = {}
	local slots: { [string]: Slot } = {}
	local building: RBXScriptConnection? = nil

	local function place(index: number): UDim2
		local i = index - 1
		return UDim2.fromOffset((i % columns) * (cell.X + gap), (i // columns) * rowHeight)
	end

	local function visibleRange(): (number, number)
		-- CanvasPosition is in screen pixels, the grid is laid out in design pixels
		local screenHeight = frame.AbsoluteSize.Y
		local scale = if screenHeight > 0 then screenHeight / view.Y else 1
		local top = frame.CanvasPosition.Y / scale - PADDING
		local first = math.floor(top / rowHeight) - 1
		local last = math.floor((top + view.Y) / rowHeight) + 1
		return math.max(1, first * columns + 1), math.min(#items, (last + 1) * columns)
	end

	-- Builds up to `budget` missing cards; returns true when everything visible is up to date.
	local function step(budget: number): boolean
		local first, last = visibleRange()
		for index = first, last do
			local item = items[index]
			local key = options.Key(item)
			local signature = options.Signature(item)
			local slot = slots[key]
			if slot and slot.Signature ~= signature then
				slot.Gui:Destroy()
				slots[key] = nil
				slot = nil :: any
			end
			if slot then
				slot.Gui.Position = place(index)
			else
				if budget <= 0 then
					return false
				end
				budget -= 1
				slots[key] = {
					Signature = signature,
					Gui = options.Build(item, {
						Position = place(index),
						Size = UDim2.fromOffset(cell.X, cell.Y),
						Parent = frame,
					}),
				}
			end
		end
		return true
	end

	local function stop()
		if building then
			building:Disconnect()
			building = nil
		end
	end

	local function dropHidden()
		local first, last = visibleRange()
		local keep: { [string]: boolean } = {}
		for index = first, last do
			keep[options.Key(items[index])] = true
		end
		for key, slot in slots do
			if not keep[key] then
				slot.Gui:Destroy()
				slots[key] = nil
			end
		end
	end

	local function refresh()
		dropHidden()
		if building or step(BUILDS_PER_FRAME) then
			return
		end
		building = RunService.Heartbeat:Connect(function()
			if step(BUILDS_PER_FRAME) then
				stop()
			end
		end)
	end

	maid:Add(frame:GetPropertyChangedSignal("CanvasPosition"):Connect(refresh))
	maid:Add(stop :: any)

	return {
		Frame = frame,
		Columns = columns,
		SetItems = function(list: { any })
			items = list
			local rows = math.ceil(#list / columns)
			frame.CanvasSize = UDim2.fromOffset(0, math.max(0, rows * rowHeight - gap) + PADDING * 2)
			refresh()
		end,
		ScrollToTop = function()
			frame.CanvasPosition = Vector2.zero
		end,
	}
end

return VirtualGrid
