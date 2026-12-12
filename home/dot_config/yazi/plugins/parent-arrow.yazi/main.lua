--- @sync entry
local function entry(_, job)
	local parent = cx.active.parent
	if not parent then
		return
	end

	local step = tonumber(job.args[1])
	if not step or step == 0 then
		return
	end

	local index = parent.cursor + 1 + step
	while index >= 1 and index <= #parent.files do
		local target = parent.files[index]
		if target and target.cha.is_dir then
			ya.emit("cd", { target.url })
			return
		end
		index = index + step
	end
end

return { entry = entry }
