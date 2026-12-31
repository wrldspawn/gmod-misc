local TAG = "spray_preview"

local decalfrequency = GetConVar("decalfrequency")

local sprayTrace = {}
local sprayTraceData = {
	mask = MASK_SOLID_BRUSHONLY,
	collisiongroup = COLLISION_GROUP_NONE,
	filter = function(ent)
		if ent:IsWorld() then return true end
	end,
	output = sprayTrace,
}
local function GetSprayTrace(ply)
	local pos = ply:EyePos()
	local forward = ply:GetAimVector()

	sprayTraceData.start = pos
	sprayTraceData.endpos = pos + forward * 128
	util.TraceLine(sprayTraceData)

	return sprayTrace
end

local holding = false

hook.Add("PlayerBindPress", TAG, function(ply, bind, pressed, code)
	if pressed and bind ~= nil then
		if bind:find("impulse 201") then
			local trace = GetSprayTrace(ply)
			if trace.StartPos:Distance(trace.HitPos) <= 128 then
				holding = true
				return true
			end
		elseif bind == "+attack" and holding then
			holding = false
			return true
		end
	end
end)

local spraying = false
local nextSpray = 0
hook.Add("CreateMove", TAG, function(cmd)
	local key = input.LookupBinding("impulse 201")
	if not key then return end
	local keyCode = input.GetKeyCode(key)

	if holding and input.WasKeyReleased(keyCode) then
		spraying = true
		holding = false
	elseif spraying then
		cmd:SetImpulse(201)
		if CurTime() > nextSpray then
			nextSpray = CurTime() + decalfrequency:GetFloat()
		end
		timer.Simple(0, function()
			spraying = false
		end)
	end
end)

local spray = GetConVar("cl_logofile"):GetString():gsub("^materials/", "")
local spray_mat = CreateMaterial(TAG, "UnlitGeneric", {
	["$basetexture"] = spray,
	["$vertexcolor"] = 1,
	["$vertexalpha"] = 1,
})

local useSpraymesh = false
local generateHTMLTexture, addSquareToPoints, spraymesh_url
local makeSprayMesh = function() end
local lastSMMesh = {}
local COLOR_SPRAYMESH = Color(255, 255, 255, 128)
if spraymesh then
	local function getupvalues(f)
		local i, t = 0, {}

		while true do
			i = i + 1
			local key, val = debug.getupvalue(f, i)
			if not key then break end
			t[key] = val
		end

		return t
	end
	local smUpvalues = getupvalues(spraymesh.PlaceSpray)
	generateHTMLTexture = smUpvalues.generateHTMLTexture
	addSquareToPoints = smUpvalues.addSquareToPoints
	spraymesh_url = GetConVar("spraymesh_url")

	if not generateHTMLTexture or not addSquareToPoints or not spraymesh_url then
		useSpraymesh = false
		return
	else
		useSpraymesh = true

		makeSprayMesh = function()
			if not sprayTrace.Hit then return end

			if lastSMMesh.mesh and lastSMMesh.mesh:IsValid() then
				lastSMMesh.mesh:Destroy()
			end


			local hitpos, hitnormal, tracenormal = sprayTrace.HitPos, sprayTrace.HitNormal, sprayTrace.Normal

			local anglenormal = tracenormal:Angle()
			anglenormal:Normalize()

			local url = spraymesh_url:GetString()

			local pos = hitpos + hitnormal
			local points, coords = {}, {}

			local tangang = hitnormal:Angle()
			tangang:Normalize()

			local angToRotateBy = 0
			if tangang.p < 0 then
				angToRotateBy = 180 + (anglenormal - tangang).y
			elseif tangang.p > 0 then
				angToRotateBy = 180 + (tangang - anglenormal).y
			end

			tangang:RotateAroundAxis(tangang:Forward(), angToRotateBy)

			local coordDist = spraymesh.COORD_DIST_DEFAULT
			local res = spraymesh.MESH_RESOLUTION

			coordDist = coordDist * (1 / res) * 30

			for ix = 0, res - 1 do
				coords[ix] = {}

				for iy = 0, res - 1 do
					coords[ix][iy] = {}

					local coord = coords[ix][iy]

					--local yawMultiplier = math.abs(tangang.p) / 180
					--tangang.y = math.Remap(yawMultiplier, 0, 1, anglenormal.y, tangang.p)

					coord.pos = pos + (-(tangang:Right() * ix) + (tangang:Up() * iy)) * coordDist
					coord.pos = coord.pos + (tangang:Right() * coordDist * res / 2) - (tangang:Up() * coordDist * res / 1.8)

					if not (ix == 0 and iy == 0) then
						local testtr = util.TraceLine({
							start = coord.pos + hitnormal * 16,
							endpos = coord.pos - hitnormal * 16,
							filter = function(ent)
								if ent:IsWorld() then return true end
							end
						})

						if not testtr.Hit or not testtr.HitWorld then
							if ix == 0 then
								coord.pos = coords[ix][iy - 1].pos
							else
								coord.pos = coords[ix - 1][iy].pos
							end

							coord.bad = true
						else
							coord.pos = testtr.HitPos + hitnormal
						end
					end

					coord.u, coord.v = 0, 0
					coord.bitnormal = 1
					coord.tangent = 1
					coord.normal = hitnormal

					coord.color = COLOR_WHITE
				end
			end

			for ix = 0, res - 2 do
				for iy = 0, res - 2 do
					addSquareToPoints(ix, iy, points, coords)
				end
			end

			lastSMMesh = {}
			lastSMMesh.mesh = Mesh()
			lastSMMesh.mesh:BuildFromTriangles(points)
			lastSMMesh.imaterial = generateHTMLTexture(url, lastSMMesh)
		end
	end
end

hook.Add("HUDPaint", TAG, function()
	if not holding then return end

	surface.SetFont("CloseCaption_Normal")

	local _, h = surface.GetTextSize("W")
	local y = ScrH() / 2 + h * 6

	local trace = GetSprayTrace(LocalPlayer())
	local str = ""
	local r, g, b = 0, 255, 0
	if not trace.Hit then
		str = "Too far from a surface"
		r = 255
		g = 0

		if useSpraymesh then
			makeSprayMesh()
			if lastSMMesh.imaterial then
				surface.SetMaterial(lastSMMesh.imaterial)
			else
				surface.SetMaterial(spray_mat)
			end
		else
			surface.SetMaterial(spray_mat)
		end
		surface.SetDrawColor(255, 255, 255)
		surface.DrawTexturedRect(ScrW() / 2 - 128, ScrH() / 2 - 128, 256, 256)
	elseif LocalPlayer():GetNW2Float("spray_preview_next", nextSpray) > CurTime() then
		str = "Spray on cooldown"
		r = 255
		g = 0
	else
		local sprayKeyName = input.LookupBinding("impulse 201")
		str = "Release " .. sprayKeyName:upper() .. " to spray"
	end
	local w = surface.GetTextSize(str)
	local x = ScrW() / 2 - w / 2

	surface.SetTextPos(x, y)
	surface.SetTextColor(r, g, b)
	surface.DrawText(str, true)

	y = y + h + 4

	surface.SetFont("HudSelectionText")

	local keyName = input.LookupBinding("+attack", true)
	local bound = false

	if not keyName then
		keyName = "<+attack not bound>"
	else
		keyName = "[" .. keyName:upper() .. "]"
		bound = true
	end

	local keyText = keyName
	local helpText = " to cancel"

	local tw = surface.GetTextSize(keyText .. helpText)

	x = ScrW() / 2 - tw / 2

	r, g, b = 255, 255, 255
	if not bound then
		g = 192
		b = 192
	end
	surface.SetTextPos(x, y)
	surface.SetTextColor(r, g, b)
	local kw = surface.GetTextSize(keyText)
	surface.DrawText(keyText)

	surface.SetTextPos(x + kw, y)
	surface.SetTextColor(192, 192, 192)
	surface.DrawText(helpText)
end)

local SPRAY_CAN_OFFSET = Vector(0, 0, 4)
local NO_HDR = Vector(0.8, 0, 0)
hook.Add("PostDrawTranslucentRenderables", TAG, function()
	if not holding then return end

	local trace = GetSprayTrace(LocalPlayer())
	local pos = trace.HitPos
	local norm = trace.HitNormal

	if not trace.Hit then return end

	if useSpraymesh then
		makeSprayMesh()
		local meshToDraw = lastSMMesh.mesh
		if meshToDraw and meshToDraw:IsValid() then
			render.SetMaterial(lastSMMesh.imaterial)
			meshToDraw:Draw()
			return
		end
	end

	local up = Vector(0, 0, 1)
	if norm.z == 1 then
		up.y = 1
		up.z = 0
	elseif norm.z == -1 then
		up.y = -1
		up.z = 0
	end
	if norm.z == 0 then
		pos = pos + SPRAY_CAN_OFFSET
	elseif norm.z == 1 then
		pos = pos + (up * 2)
	end

	local ang = norm:AngleEx(up)
	ang:RotateAroundAxis(ang:Up(), 90)
	ang:RotateAroundAxis(ang:Forward(), 90)

	local tone = render.GetToneMappingScaleLinear()
	render.SetToneMappingScaleLinear(NO_HDR)
	cam.Start3D2D(pos + ang:Up() * 0.1, ang, 1)

	surface.SetMaterial(spray_mat)
	surface.SetDrawColor(255, 255, 255, 128)
	surface.DrawTexturedRect(-32, -32, 64, 64)

	cam.End3D2D()
	render.SetToneMappingScaleLinear(tone)
end)
