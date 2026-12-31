local mp_teamplay = GetConVar("oc_teamplay")
hook.Add("ShouldIRCRelay", "oc_teamplay", function(ply, _, isTeam)
	if mp_teamplay == nil then
		mp_teamplay = GetConVar("oc_teamplay")
	end

	if isTeam and mp_teamplay:GetBool() then
		return false
	end
end)
