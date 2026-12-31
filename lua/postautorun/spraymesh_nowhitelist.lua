-- what could go wrong :clueless:
if not spraymesh then return end

function spraymesh.IsValidImageURL(url)
	-- Needs to be HTTPS
	if not url:StartWith("https://") then return false end

	if not url:EndsWith("/") then url = url .. "/" end

	-- Must have a valid file extension
	local extension = string.match(url, "%.(%w+)/$")
	if not extension or not spraymesh.VALID_URL_EXTENSIONS_IMAGE[extension] then return false end

	-- Must be 512 characters or fewer
	if #url > 512 then return false end

	return true
end

function spraymesh.IsValidVideoURL(url)
	-- Needs to be HTTPS
	if not url:StartWith("https://") then return false end

	if not url:EndsWith("/") then url = url .. "/" end

	-- Must have a valid file extension
	local extension = string.match(url, "%.(%w+)/$")
	if not extension or not spraymesh.VALID_URL_EXTENSIONS_VIDEO[extension] then return false end

	-- Must be 512 characters or fewer
	if #url > 512 then return false end

	return true
end
