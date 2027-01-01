local TAG = "joinleave"

local MSG_CONNECT = 0
local MSG_DISCONNECT = 1
local MSG_SPAWNED = 2
local MSG_UPDATE_COLOR = 3

if SERVER then
	util.AddNetworkString(TAG)

	local connecttimes = {}

	gameevent.Listen("player_connect")
	hook.Add("player_connect", TAG, function(data)
		if tobool(data.bot) then return end

		connecttimes[data.userid] = {
			connect = SysTime()
		}

		net.Start(TAG)
		net.WriteUInt(MSG_CONNECT, 3)
		net.WriteString(data.name)
		net.WriteString(data.networkid)
		net.Broadcast()
	end)

	gameevent.Listen("player_disconnect")
	hook.Add("player_disconnect", TAG, function(data)
		local gaveup = false
		local time = connecttimes[data.userid]
		if time then
			if not time.spawned then gaveup = true end
			connecttimes[data.userid] = nil
		end

		net.Start(TAG)
		net.WriteUInt(MSG_DISCONNECT, 3)
		net.WriteBool(gaveup)
		net.WriteUInt(data.userid, 15)
		net.WriteString(data.name)
		net.WriteString(data.networkid)
		net.WriteString(data.reason)
		net.Broadcast()
	end)

	hook.Add("PlayerInitialSpawn", TAG, function(ply)
		if not ply:IsBot() then
			local uid = ply:UserID()
			if not connecttimes[uid] then
				connecttimes[uid] = {}
			end
			connecttimes[uid].spawned = SysTime()
		else
			timer.Simple(0.1, function()
				net.Start(TAG)
				net.WriteUInt(MSG_SPAWNED, 3)
				net.WritePlayer(ply)
				net.WriteString(ply:Nick())
				net.WriteString(ply:SteamID())
				net.WriteUInt(0, 12)
				net.Broadcast()
			end)
		end
	end)

	gameevent.Listen("OnRequestFullUpdate")
	hook.Add("OnRequestFullUpdate", TAG, function(data)
		local times = connecttimes[data.userid]
		if not times then return end
		local now = SysTime()

		local spawnDelta = math.ceil(times.spawned - (times.connect or times.spawned))
		local netDelta = math.ceil(now - times.spawned)

		connecttimes[data.userid] = nil

		MsgN(data.name .. " connected in " .. spawnDelta .. "s (spawned in " .. netDelta .. "s)")

		local ply = Player(data.userid)

		timer.Simple(0, function()
			net.Start(TAG)
			net.WriteUInt(MSG_SPAWNED, 3)
			net.WritePlayer(ply)
			net.WriteString(data.name)
			net.WriteString(data.networkid)
			net.WriteUInt(spawnDelta + netDelta, 12)
			net.Broadcast()
		end)
	end)

	hook.Add("PlayerChangedTeam", TAG, function(ply)
		net.Start(TAG)
		net.WriteUInt(MSG_UPDATE_COLOR, 3)
		net.WritePlayer(ply)
		net.Broadcast()
	end)

	hook.Add("ClientSignOnStateChanged", TAG, function(uid, old, new)
		if old == SIGNONSTATE_CHANGELEVEL then
			if not connecttimes[uid] then
				connecttimes[uid] = {}
			end
			connecttimes[uid].connect = SysTime()
		end
	end)
elseif CLIENT then
	local COLOR_PREFIX = Color(128, 128, 255)
	local COLOR_WHITE = Color(255, 255, 255)
	local COLOR_GRAY = Color(164, 164, 164)
	local COLOR_GREEN = Color(128, 255, 128)
	local COLOR_RED = Color(255, 128, 128)
	local COLOR_YELLOW = Color(255, 255, 100)

	local teamcolors = {}

	local function makeFakePlayer(name, steamid, color)
		local obj = Vector() -- for userdata C type
		local t = {
			IsPlayer = function() return true end,
			GetPlayerColor = function() return color:ToVector() end,
			Nick = function() return name end,
			SteamID64 = function() return util.SteamIDTo64(steamid) end,
			IsValid = function() return true end,
			IsBot = function() return steamid == "BOT" end,
		}
		debug.setmetatable(obj, {
			__index = t,
			MetaName = "Entity",
		})

		return obj
	end

	net.Receive(TAG, function()
		local msg = net.ReadUInt(3)

		if msg == MSG_CONNECT then
			local name = net.ReadString()
			local steamid = net.ReadString()

			local parts = { COLOR_GREEN, "+ " }

			if LuaHudChat then
				table.insert(parts, makeFakePlayer(name, steamid, COLOR_PREFIX))
			else
				table.insert(parts, COLOR_PREFIX)
				table.insert(parts, name)
				table.insert(parts, COLOR_GRAY)
				table.insert(parts, " (" .. steamid .. ")")
			end

			table.insert(parts, COLOR_WHITE)
			table.insert(parts, " is connecting")

			chat.AddText(unpack(parts))
		elseif msg == MSG_DISCONNECT then
			local gaveup = net.ReadBool()
			local userid = net.ReadUInt(15)
			local name = net.ReadString()
			local steamid = net.ReadString()
			local reason = net.ReadString()

			local ply = Player(userid)

			local color = teamcolors[userid] or COLOR_YELLOW

			local parts = { COLOR_RED, "- " }

			if ply:IsValid() then
				table.insert(parts, ply)
			else
				if LuaHudChat then
					table.insert(parts, makeFakePlayer(name, steamid, color))
				else
					table.insert(parts, color)
					table.insert(parts, name)
				end
			end

			if not LuaHudChat then
				table.insert(parts, COLOR_GRAY)
				table.insert(parts, " (" .. steamid .. ")")
			end

			table.insert(parts, COLOR_WHITE)
			if gaveup and reason == "Disconnect by user." then
				table.insert(parts, " gave up connecting")
			else
				table.insert(parts, " disconnected")
				if reason ~= "Disconnect by user." then
					table.insert(parts, COLOR_GRAY)
					table.insert(parts, " (" .. reason .. ")")
				end
			end

			chat.AddText(unpack(parts))
		elseif msg == MSG_SPAWNED then
			local ply = net.ReadPlayer()
			local name = net.ReadString()
			local steamid = net.ReadString()
			local time = net.ReadUInt(12)

			timer.Simple(0.1, function()
				if not IsValid(ply) then return end

				local color = hook.Run("GetTeamColor", ply)
				teamcolors[ply:UserID()] = color

				local parts = { COLOR_GREEN, "\xE2\x96\xB8 ", ply, COLOR_WHITE, " has spawned" }
				if not LuaHudChat then
					table.insert(parts, 4, " (" .. steamid .. ")")
					table.insert(parts, 4, COLOR_GRAY)
				end
				if time > 0 then
					table.insert(parts, COLOR_GRAY)
					table.insert(parts, string.format(" (in %ds)", time))
				end

				chat.AddText(unpack(parts))
			end)
		elseif msg == MSG_UPDATE_COLOR then
			local ply = net.ReadPlayer()
			timer.Simple(0, function()
				if not IsValid(ply) then return end

				local color = hook.Run("GetTeamColor", ply)
				teamcolors[ply:UserID()] = color
			end)
		end
	end)

	hook.Add("InitPostEntity", TAG, function()
		for _, ply in player.Iterator() do
			local color = hook.Run("GetTeamColor", ply)
			teamcolors[ply:UserID()] = color
		end
	end)

	hook.Add("ChatText", TAG, function(idx, name, text, msg)
		if msg == "joinleave" then return true end
	end)
end
