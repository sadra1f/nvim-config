local augroup = vim.api.nvim_create_augroup
local config_group = augroup("TheConfig", {})

local autocmd = vim.api.nvim_create_autocmd
local yank_group = augroup("HighlightYank", {})
local highlight_yank = vim.hl.hl_op or vim.hl.on_yank

local current_tab = 0
local last_tab = 0
local current_tabpage

vim.filetype.add({
	extension = {
		templ = "templ",
		pcss = "css",
	},
})

autocmd("TextYankPost", {
	group = yank_group,
	pattern = "*",
	callback = function()
		highlight_yank({
			higroup = "IncSearch",
			timeout = 40,
		})
	end,
})

autocmd({ "BufWritePre" }, {
	group = config_group,
	pattern = "*",
	command = [[%s/\s\+$//e]],
})

-- autocmd("BufEnter", {
-- 	group = config_group,
-- 	callback = function()
-- 		pcall(vim.cmd.colorscheme, "catppuccin")
-- 		-- if vim.bo.filetype == "zig" then
-- 		-- 	pcall(vim.cmd.colorscheme, "tokyonight-night")
-- 		-- else
-- 		-- 	pcall(vim.cmd.colorscheme, "rose-pine-moon")
-- 		-- end
-- 	end,
-- })

autocmd("LspAttach", {
	group = config_group,
	callback = function(e)
		local function show_diagnostic_after_jump(_, bufnr)
			vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
		end

		vim.keymap.set("n", "gd", function()
			vim.lsp.buf.definition()
		end, { buffer = e.buf, desc = "Go to definition" })
		vim.keymap.set("n", "gD", "<cmd>tab split | lua vim.lsp.buf.definition()<CR>", {
			buffer = e.buf,
			desc = "Go to definition in a new tab",
		})
		vim.keymap.set("n", "K", function()
			vim.lsp.buf.hover()
		end, { buffer = e.buf, desc = "Show hover documentation" })
		vim.keymap.set("n", "<leader>vws", function()
			vim.lsp.buf.workspace_symbol()
		end, { buffer = e.buf, desc = "Search workspace symbols" })
		vim.keymap.set("n", "<leader>vd", function()
			vim.diagnostic.open_float()
		end, { buffer = e.buf, desc = "Show diagnostics under cursor" })
		vim.keymap.set("n", "<leader>vca", function()
			vim.lsp.buf.code_action()
		end, { buffer = e.buf, desc = "Show code actions" })
		vim.keymap.set("n", "<leader>vrr", function()
			vim.lsp.buf.references()
		end, { buffer = e.buf, desc = "Find references" })
		vim.keymap.set("n", "<leader>vrn", function()
			vim.lsp.buf.rename()
		end, { buffer = e.buf, desc = "Rename symbol" })
		vim.keymap.set("i", "<C-h>", function()
			vim.lsp.buf.signature_help()
		end, { buffer = e.buf, desc = "Show signature help" })
		vim.keymap.set("n", "[d", function()
			vim.diagnostic.jump({ count = 1, on_jump = show_diagnostic_after_jump })
		end, { buffer = e.buf, desc = "Go to next diagnostic" })
		vim.keymap.set("n", "]d", function()
			vim.diagnostic.jump({ count = -1, on_jump = show_diagnostic_after_jump })
		end, { buffer = e.buf, desc = "Go to previous diagnostic" })
	end,
})

autocmd("FileType", {
	pattern = "htmldjango",
	callback = function()
		vim.bo.filetype = "html"
	end,
	-- Make sure it's not run recursively
	group = vim.api.nvim_create_augroup("DjangoHTMLFix", { clear = true }),
})

autocmd({ "BufRead", "BufNewFile" }, {
	pattern = {
		"docker-compose.yml",
		"docker-compose.yaml",
		"docker-compose.dev.yml",
		"docker-compose.dev.yaml",
		"docker-compose.prod.yml",
		"docker-compose.prod.yaml",
		"compose.yml",
		"compose.yaml",
		"compose.dev.yml",
		"compose.dev.yaml",
		"compose.prod.yml",
		"compose.prod.yaml",
	},
	callback = function()
		vim.bo.filetype = "yaml.docker-compose"
	end,
	group = vim.api.nvim_create_augroup("DockerComposeFix", { clear = true }),
})

autocmd("TabEnter", {
	group = vim.api.nvim_create_augroup("NeotreeOpen", { clear = true }),
	callback = function()
		current_tabpage = vim.api.nvim_get_current_tabpage()
		current_tab = vim.fn.tabpagenr()
		last_tab = vim.fn.tabpagenr("$")

		-- tab-local flag so it only runs once per tab
		if vim.t.neotree_opened or vim.t.codecompanion_cli then
			return
		end

		vim.t.neotree_opened = true

		-- defer to avoid E788
		vim.schedule(function()
			require("neo-tree.command").execute({
				reveal = true,
				dir = vim.uv.cwd(),
			})
			-- keep cursor in previous window
			vim.cmd("noautocmd wincmd p")
		end)
	end,
})

autocmd("TabClosed", {
	group = vim.api.nvim_create_augroup("TabCloseGoPrevious", { clear = true }),
	callback = function()
		if current_tabpage and vim.api.nvim_tabpage_is_valid(current_tabpage) then
			return
		end

		-- If there is a previous tab and we aren't on the last tab, go to it
		if vim.fn.tabpagenr() > 1 and current_tab < last_tab then
			vim.cmd("tabprevious")
		end
	end,
})
