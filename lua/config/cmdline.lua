local api = vim.api
local namespace = api.nvim_create_namespace("cmdline-cwd")

api.nvim_create_autocmd("VimEnter", {
	once = true,
	callback = function()
		if #api.nvim_list_uis() == 0 then
			return
		end

		local ok, ui = pcall(require, "vim._core.ui2")
		if not ok then
			return
		end

		ui.enable()
		ui.check_targets()

		local cwd
		local function update_cwd()
			cwd = vim.fn.strtrans(vim.fn.fnamemodify(vim.fn.getcwd(), ":~"))
			local win = ui.wins.cmd
			if api.nvim_win_is_valid(win) then
				api.nvim__redraw({ win = win, valid = false })
			end
		end

		update_cwd()
		api.nvim_create_autocmd({ "DirChanged", "WinEnter", "TabEnter" }, {
			callback = update_cwd,
		})

		api.nvim_set_decoration_provider(namespace, {
			on_win = function(_, win, buf)
				if win ~= ui.wins.cmd or api.nvim_win_get_height(win) ~= 1 or api.nvim_buf_line_count(buf) ~= 1 then
					return false
				end

				local line = api.nvim_buf_get_lines(buf, 0, 1, false)[1]
				local start = math.min(api.nvim_win_get_width(win), vim.o.columns) - vim.fn.strdisplaywidth(cwd)
				if vim.fn.strdisplaywidth(line) >= start then
					return false
				end

				-- Give the command line's built-in indicators priority over the directory.
				local overlays = api.nvim_buf_get_extmarks(buf, ui.ns, 0, -1, { details = true, type = "virt_text" })
				for _, mark in ipairs(overlays) do
					local details = mark[4]
					if not details.invalid then
						local chunks = {}
						for _, chunk in ipairs(details.virt_text) do
							chunks[#chunks + 1] = chunk[1]
						end
						local text = table.concat(chunks):gsub("%s+$", "")
						local col = vim.fn.strdisplaywidth(line:sub(1, mark[3]))
						if text ~= "" and col + vim.fn.strdisplaywidth(text, col) >= start then
							return false
						end
					end
				end

				api.nvim_buf_set_extmark(buf, namespace, 0, 0, {
					ephemeral = true,
					virt_text = { { cwd, "CmdlineCwd" } },
					virt_text_win_col = start,
					hl_mode = "combine",
				})
				return false
			end,
		})
	end,
})
