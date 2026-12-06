local M = {}

function R(name)
	require("plenary.reload").reload_module(name)
end

function SetColors(color)
	color = color or "catppuccin"
	vim.cmd.colorscheme(color)

	local term_hl = "Normal:NormalFloat,EndOfBuffer:NormalFloat,SignColumn:NormalFloat"
	vim.api.nvim_create_autocmd({ "TermOpen", "BufWinEnter", "WinEnter" }, {
		callback = function()
			local win = vim.api.nvim_get_current_win()
			if vim.bo.buftype == "terminal" then
				vim.wo[win].winhighlight = term_hl
			elseif vim.wo[win].winhighlight == term_hl then
				vim.wo[win].winhighlight = ""
			end
		end,
	})
end

function M.close_tab_and_buffers()
	local target = vim.api.nvim_get_current_tabpage()

	-- if there was only one tab, open an empty one so the original can be closed
	if #vim.api.nvim_list_tabpages() == 1 then
		vim.cmd("tabnew")
	end

	-- buffers shown in the tab being closed
	local to_close = {}
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(target)) do
		to_close[vim.api.nvim_win_get_buf(win)] = true
	end

	-- buffers still shown in other tabs must stay
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		if tab ~= target then
			for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
				to_close[vim.api.nvim_win_get_buf(win)] = nil
			end
		end
	end

	vim.cmd("tabclose " .. vim.api.nvim_tabpage_get_number(target))

	local kept = {}
	for buf in pairs(to_close) do
		if vim.api.nvim_buf_is_valid(buf) then
			if vim.bo[buf].modified then
				table.insert(kept, vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t"))
			else
				-- terminal buffers which have a running job need to be forced
				local force = vim.bo[buf].buftype == "terminal"
				pcall(vim.api.nvim_buf_delete, buf, { force = force })
			end
		end
	end

	if #kept > 0 then
		vim.notify("Kept buffers with unsaved changes: " .. table.concat(kept, ", "), vim.log.levels.WARN)
	end
end

return M
