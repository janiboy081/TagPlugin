--[[
	Draws the generated town without Roblox Studio. From PawHaven/:
		lune run tools/MapPreview.luau [output.svg]      top-down map, every part as a rectangle, sorted by height
	Next to the SVG a .json with all parts and terrain operations is written for 3D viewers.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Sim = require("../tests/sim")

local out = process.args[1] or "map.svg"
local sim = Sim.new()
sim:StartServer()
for _, problem in sim.Warnings do
	print("warning:", problem)
end
local Kit = sim:Require("World.Kit")
local WorldLayout = sim:Require("Shared.Config.WorldLayout")

local TERRAIN = {
	Grass = "#74bc5c", LeafyGrass = "#5ca654", Sand = "#f6dca0", Rock = "#8c8698", Slate = "#60587c", Water = "#3ab0d6",
	Ground = "#b08860", Air = "#74bc5c",
}

local function hex(c)
	return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local shapes, dump = {}, { parts = {}, fills = {} }
for i, fill in Kit.Fills do
	local cf, size = fill.CFrame, fill.Size
	local top = cf.Position.Y + size.Y / 2
	local color = TERRAIN[fill.Material.Name]
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	table.insert(dump.fills, { kind = fill.Kind, material = fill.Material.Name, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z } })
	if fill.Kind == "Block" and top > -30 then
		table.insert(shapes, { h = -1000 + i, svg = `<rect x="{cf.X - size.X / 2}" y="{cf.Z - size.Z / 2}" width="{size.X}" height="{size.Z}" fill="{color}"/>` })
	elseif fill.Kind ~= "Block" then
		local radius = size.X / 2
		if fill.Kind == "Ball" and cf.Y < 0 then
			radius = math.sqrt(math.max(0, radius ^ 2 - cf.Y ^ 2))
		end
		if fill.Material.Name ~= "Air" then
			table.insert(shapes, { h = -1000 + i, svg = `<circle cx="{cf.X}" cy="{cf.Z}" r="{radius}" fill="{color}" stroke="#0002"/>` })
		end
	end
end

for _, part in sim.workspace:FindFirstChild("Map"):GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 0.95 then
		local cf, size = part.CFrame, part.Size
		local shape = if part:IsA("WedgePart") then "Wedge" elseif part:IsA("Part") then part.Shape.Name else "Block"
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		table.insert(dump.parts, {
			shape = shape, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }, size = { size.X, size.Y, size.Z },
			color = hex(part.Color), t = part.Transparency, neon = part.Material.Name == "Neon",
		})
		local height = y + (math.abs(r10) * size.X + math.abs(r11) * size.Y + math.abs(r12) * size.Z) / 2
		local svg
		if shape == "Ball" then
			svg = `<circle cx="{x}" cy="{z}" r="{size.X / 2}"`
		elseif shape == "Cylinder" and math.abs(r10) > 0.9 then
			svg = `<circle cx="{x}" cy="{z}" r="{size.Y / 2}"`
		else
			-- projection of the box: its two longest horizontal axes
			local axes = {
				{ r00 * size.X / 2, r20 * size.X / 2 }, { r01 * size.Y / 2, r21 * size.Y / 2 }, { r02 * size.Z / 2, r22 * size.Z / 2 },
			}
			table.sort(axes, function(a, b)
				return a[1] ^ 2 + a[2] ^ 2 > b[1] ^ 2 + b[2] ^ 2
			end)
			local a, b = axes[1], axes[2]
			local points = {}
			for _, s in { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } } do
				table.insert(points, string.format("%.1f,%.1f", x + a[1] * s[1] + b[1] * s[2], z + a[2] * s[1] + b[2] * s[2]))
			end
			svg = `<polygon points="{table.concat(points, " ")}"`
		end
		table.insert(shapes, { h = height, svg = `{svg} fill="{hex(part.Color)}" fill-opacity="{1 - part.Transparency}"/>` })
	end
end
table.sort(shapes, function(a, b)
	return a.h < b.h
end)

local lines = { `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-700 -700 1400 1400" width="2800" height="2800">`, `<rect x="-700" y="-700" width="1400" height="1400" fill="#74bc5c"/>` }
for _, shape in shapes do
	table.insert(lines, shape.svg)
end
for i, lot in WorldLayout.Lots do
	table.insert(lines, `<rect x="{lot.X - 32}" y="{lot.Z - 32}" width="64" height="64" fill="none" stroke="#fff" stroke-dasharray="3"/><text x="{lot.X}" y="{lot.Z}" font-size="12" fill="#fff" text-anchor="middle">{i}</text>`)
end
for id, area in WorldLayout.Areas do
	table.insert(lines, `<rect x="{area.Center.X - area.Size.X / 2}" y="{area.Center.Z - area.Size.Y / 2}" width="{area.Size.X}" height="{area.Size.Y}" fill="none" stroke="#c04" stroke-opacity="0.5"/>`)
	table.insert(lines, `<text x="{area.Center.X}" y="{area.Center.Z - area.Size.Y / 2 + 9}" font-size="10" fill="#c04" text-anchor="middle">{id}</text>`)
end
table.insert(lines, "</svg>")
fs.writeFile(out, table.concat(lines, "\n"))
fs.writeFile((out:gsub("%.svg$", "") .. ".json"), serde.encode("json", dump))
print(`{#dump.parts} visible parts -> {out}`)
