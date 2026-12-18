local popup = require("plenary.popup")
local utils = require("monitor.utils")
local M = {}
Monitor_win_id = nil
Monitor_bufnr = nil

-- available resolutions per monitor, filled by getConnectedDisplays()
local resolutions = {}
-- currently active resolution per monitor (marked with * in xrandr)
local current_resolution = {}

local rates = {}
local current_rate = {}
-- preferred resolution per monitor (marked with + in xrandr)
local preferred_resolution = {}
-- highlight ranges of the current resolution and rate per menu line
local hint_highlights = {}
local ns = vim.api.nvim_create_namespace("monitor.nvim")
vim.api.nvim_set_hl(0, "MonitorCurrentResolution", { default = true, link = "Search" })
function M.close_menu()
	vim.api.nvim_win_close(Monitor_win_id, true)
	Monitor_win_id = nil
	Monitor_bufnr = nil
end

local function create_window(width)
	if Monitor_win_id ~= nil and vim.api.nvim_win_is_valid(Monitor_win_id) then
		M.close_menu()
		return
	end
	width = width or 60
	local height = 10
	local borderchars = { "─", "│", "─", "│", "╭", "╮", "╯", "╰" }
	local bufnr = vim.api.nvim_create_buf(false, false)
	local win_id, win = popup.create(bufnr, {
		title = "Monitor",
		highlight = "MonitorWindow",
		borderchars = borderchars,
		minheight = height,
		minwidth = width,
		line = math.floor(((vim.o.lines - height) / 2) - 1),
		col = math.floor((vim.o.columns - width) / 2),
	})
	vim.api.nvim_win_set_option(win.border.win_id, "winhl", "Normal:MonitorBorder")
	return {
		bufnr = bufnr,
		win_id = win_id,
	}
end

local function get_menu_items()
	local lines = vim.api.nvim_buf_get_lines(Monitor_bufnr, 0, -1, true)
	local indices = {}

	for _, line in pairs(lines) do
		if not utils.is_white_space(line) then
			table.insert(indices, line)
		end
	end

	return indices
end

local function getActiveDisplays()
	local handle, err = io.popen("xrandr --listactivemonitors")
	if not handle then
		print("Error: " .. err)
		return
	end
	local result = handle:read("*a")
	local content = {}
	for line in result:gmatch("[^\r\n]+") do
		local words = {}
		-- not elegant but the last word is always the active monitor
		for word in line:gmatch("%S+") do
			table.insert(words, word)
		end
		if #words == 4 then
			table.insert(content, words[#words])
		end
	end
	handle:close()
	return content
end

local function short_rate(rate)
	return (rate:gsub("%.0+$", ""))
end

-- builds the "{auto} -- 1:WxH(144/60) 2:WxH ..." suffix for a monitor line,
-- also returns the byte ranges of the active resolution and rate in it
local function resolution_hint(monitor)
	local modes = resolutions[monitor]
	if modes == nil or #modes == 0 then
		return " {auto}", {}
	end
	local hint = " {auto} --"
	local ranges = {}
	for i, mode in ipairs(modes) do
		local is_current = mode == current_resolution[monitor]
		local entry = i .. ":" .. mode
		hint = hint .. " "
		if is_current then
			table.insert(ranges, { #hint, #hint + #entry })
		end
		hint = hint .. entry
		-- only list the rates of resolutions that offer a choice
		local mode_rates = rates[monitor][mode]
		if #mode_rates > 1 then
			for j, rate in ipairs(mode_rates) do
				hint = hint .. (j == 1 and "(" or "/")
				local shown = short_rate(rate)
				if is_current and rate == current_rate[monitor] then
					table.insert(ranges, { #hint, #hint + #shown })
				end
				hint = hint .. shown
			end
			hint = hint .. ")"
		end
	end
	return hint, ranges
end

local function getConnectedDisplays()
	local activeDisplays = getActiveDisplays()
	local handle, err = io.popen("xrandr")
	if not handle then
		print("Error: " .. err)
		return
	end
	local result = handle:read("*a")
	local content = {}
	local index = 0
	resolutions = {}
	current_resolution = {}
	rates = {}
	current_rate = {}
	preferred_resolution = {}
	hint_highlights = {}
	local current_monitor = nil
	for line in result:gmatch("[^\r\n]+") do
		if line:match("(%S+ connected)") then
			current_monitor = line:match("(%S+) connected")
			resolutions[current_monitor] = {}
			rates[current_monitor] = {}
			if line:match("primary") then
				line = "[0] " .. line:match("(%S+ connected)") .. " (primary)"
				-- if activeDisplays ~= nil then
				-- 	table.remove(activeDisplays,
				-- 		utils.an_index_of(current_monitor, activeDisplays))
				-- end
			else
				if utils.is_string_in_list(current_monitor, activeDisplays) then
					-- if activeDisplays ~= nil then
					-- 	table.remove(activeDisplays,
					-- 		utils.an_index_of(current_monitor, activeDisplays))
					-- end
					line = "[" .. index .. "] " .. line:match("(%S+ connected)")
				else
					line = "[-1] " .. current_monitor .. " connected"
				end
			end
			table.insert(content, line)
			index = index + 1
		elseif line:match("^%s") then
			-- indented lines below a connected output list its modes and rates:
			-- "   1920x1080     60.00*+  59.97" (* = active, + = preferred)
			local mode, rest = line:match("^%s+(%d+x%d+%a*)(%s.*)$")
			if current_monitor ~= nil and mode ~= nil then
				if not utils.is_string_in_list(mode, resolutions[current_monitor]) then
					table.insert(resolutions[current_monitor], mode)
					rates[current_monitor][mode] = {}
				end
				local mode_rates = rates[current_monitor][mode]
				for rate, flags in rest:gmatch("(%d+%.%d+)([%*%+ ]*)") do
					if not utils.is_string_in_list(rate, mode_rates) then
						table.insert(mode_rates, rate)
					end
					if flags:match("%*") then
						current_resolution[current_monitor] = mode
						current_rate[current_monitor] = rate
					end
					if flags:match("%+") then
						preferred_resolution[current_monitor] = mode
					end
				end
			end
		else
			-- disconnected outputs can also list modes, ignore those
			current_monitor = nil
		end
	end
	-- if activeDisplays ~= nil then
	-- 	for i, line in pairs(activeDisplays) do
	-- 	    -- substract -1 because of primary display
	-- 		table.insert(content, "[" .. (i + index - 1) .. "] " .. line .. " connected")
	-- 	end
	-- end
	handle:close()
	for i, cline in ipairs(content) do
		local hint, ranges = resolution_hint(cline:match("(%S+) connected"))
		hint_highlights[i] = {}
		for _, range in ipairs(ranges) do
			table.insert(hint_highlights[i], { #cline + range[1], #cline + range[2] })
		end
		content[i] = cline .. hint
	end
	return content
end
local function removeNotConnectedDisplays()
	local activeDisplays = getActiveDisplays()
	if activeDisplays ~= nil then
		local handle, err = io.popen("xrandr")
		local result = handle:read("*a")
		if not handle then
			print("Error: " .. err)
			return
		end
		for line in result:gmatch("[^\r\n]+") do
			local monitor = line:match("(%S+) connected")
			if monitor ~= nil then
				table.remove(activeDisplays, utils.an_index_of(monitor, activeDisplays))
			end
		end
		-- now remove all left overs dangling config
		local output = ""
		for _, lostActiveMonitor in pairs(activeDisplays) do
			output = output .. " --output " .. lostActiveMonitor .. " --off"
		end
		-- remove them

		local cmd = "xrandr " .. output
		local handle, err = io.popen(cmd)
	else
		print("Error no active Monitor")
		return
	end
end

local function mode_flag(line)
	local monitor = line:match("(%S+) connected")
	local token = line:match("{(%S+)}")
	if token == nil then
		return " --auto"
	end
	local res, rate = token:match("^([^@]*)@(.*)$")
	res = res or token
	local modes = resolutions[monitor] or {}
	local mode = nil
	if res == "auto" or res == "" then
		if rate == nil then
			return " --auto"
		end
		-- --rate is unreliable together with --auto, so name the preferred mode
		mode = preferred_resolution[monitor] or current_resolution[monitor] or modes[1]
		if mode == nil then
			return " --auto"
		end
	elseif res:match("^%d+x%d+%a*$") then
		mode = res
	elseif tonumber(res) ~= nil and modes[tonumber(res)] ~= nil then
		mode = modes[tonumber(res)]
	else
		print("Invalid resolution '" .. res .. "' for " .. (monitor or "?") .. ", falling back to auto")
		return " --auto"
	end
	local flag = " --mode " .. mode
	if rate == nil then
		return flag
	end
	if not rate:match("^%d+%.?%d*$") then
		print("Invalid refresh rate '" .. rate .. "' for " .. monitor .. ", using the default rate of " .. mode)
		return flag
	end
	-- xrandr picks the closest available rate itself, just say when it differs
	local available = (rates[monitor] or {})[mode]
	if available ~= nil and #available > 0 then
		local wanted = tonumber(rate)
		local closest = available[1]
		for _, r in ipairs(available) do
			if math.abs(tonumber(r) - wanted) < math.abs(tonumber(closest) - wanted) then
				closest = r
			end
		end
		if math.abs(tonumber(closest) - wanted) > 0.5 then
			print(
				monitor
					.. " has no "
					.. rate
					.. " Hz at "
					.. mode
					.. ", xrandr will use the closest: "
					.. short_rate(closest)
					.. " Hz"
			)
		end
	end
	return flag .. " --rate " .. rate
end

function M.activate(options)
	removeNotConnectedDisplays()
	local lines = get_menu_items()
	-- find primary display
	local primaryIndex = nil
	for index, line in pairs(lines) do
		if line:match("primary") then
			primaryIndex = index
		end
	end
	local primary = "--output "
		.. lines[primaryIndex]:match("(%S+) connected")
		.. " --primary"
		.. mode_flag(lines[primaryIndex])
	local output = primary
	for index, line in pairs(lines) do
		if index ~= primaryIndex then
			local sameAs = false
			local displayGroup = tonumber(line:match("%[([-]?%d+)%]"))
			if displayGroup == -1 then
				output = output .. " --output " .. line:match("(%S+) connected") .. " --auto --off"
			end
			for _index, _line in pairs(lines) do
				if tonumber(_line:match("%[(%d+)%]")) == displayGroup and _index ~= index then
					sameAs = true
					output = output
						.. " --output "
						.. line:match("(%S+) connected")
						.. mode_flag(line)
						.. " --same-as "
						.. _line:match("(%S+) connected")
				end
			end
			if not sameAs then
				if index > primaryIndex then
					output = output
						.. " --output "
						.. line:match("(%S+) connected")
						.. mode_flag(line)
						.. " --right-of "
						.. lines[primaryIndex]:match("(%S+) connected")
				else
					output = output
						.. " --output "
						.. line:match("(%S+) connected")
						.. mode_flag(line)
						.. " --left-of "
						.. lines[primaryIndex]:match("(%S+) connected")
				end
			end
		end
	end
	if options.close then
		M.close_menu()
	end
	local cmd = "xrandr " .. output
	local handle, err = io.popen(cmd)
	-- print(cmd)
end

function M.monitor(...)
	local args = { ... }
	-- loop over all result lines
	local content = getConnectedDisplays()
	local width = 60
	for _, line in ipairs(content) do
		width = math.max(width, #line + 2)
	end
	width = math.min(width, vim.o.columns - 4)
	local win_info = create_window(width)
	if win_info == nil then
		return
	end
	Monitor_win_id = win_info.win_id
	Monitor_bufnr = win_info.bufnr
	-- check for toggle
	vim.api.nvim_win_set_option(Monitor_win_id, "number", true)
	-- keep long resolution lists on one line, scrollable to the right
	vim.api.nvim_win_set_option(Monitor_win_id, "wrap", false)
	vim.api.nvim_buf_set_name(Monitor_bufnr, "Monitor-menu")
	vim.api.nvim_buf_set_lines(Monitor_bufnr, 0, #content, false, content)
	for lnum, ranges in pairs(hint_highlights) do
		for _, range in ipairs(ranges) do
			vim.api.nvim_buf_set_extmark(Monitor_bufnr, ns, lnum - 1, range[1], {
				end_col = range[2],
				hl_group = "MonitorCurrentResolution",
			})
		end
	end
	vim.api.nvim_buf_set_option(Monitor_bufnr, "filetype", "monitor")
	vim.api.nvim_buf_set_option(Monitor_bufnr, "buftype", "acwrite")
	vim.api.nvim_buf_set_option(Monitor_bufnr, "bufhidden", "delete")
	vim.api.nvim_buf_set_keymap(
		Monitor_bufnr,
		"n",
		"<CR>",
		"<Cmd>lua require('monitor.monitor').activate({close=true})<CR>",
		{}
	)
	vim.api.nvim_buf_set_keymap(
		Monitor_bufnr,
		"n",
		"<space>t",
		"<Cmd>lua require('monitor.monitor').activate({close=false})<CR>",
		{}
	)
	vim.api.nvim_buf_set_keymap(
		Monitor_bufnr,
		"n",
		"q",
		"<Cmd>lua require('monitor.monitor').close_menu()<CR>",
		{ silent = true }
	)
	vim.api.nvim_buf_set_keymap(
		Monitor_bufnr,
		"n",
		"<Esc>",
		"<Cmd>lua require('monitor.monitor').close_menu()<CR>",
		{ silent = true }
	)
end

return M
