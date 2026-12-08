-- CodeCompanion owns the CLI instances for the lifetime of their terminals.
local agent_sessions = setmetatable({}, { __mode = "v" })
local agent_tabs = {}

local function find_agent_session(agent)
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		local session = agent_sessions[vim.api.nvim_win_get_buf(win)]
		if session and session.agent_name == agent and session.provider:is_running() then
			return session, win
		end
	end
end

local function focus_agent_window(win)
	if vim.api.nvim_win_is_valid(win) then
		vim.api.nvim_set_current_win(win)
		vim.cmd.startinsert()
	end
end

local function open_agent(agent, prompt)
	local text
	if prompt then
		-- Capture the file or selection before opening or focusing the terminal.
		local context = require("codecompanion.utils.context").get()
		text = require("codecompanion.interactions.cli").resolve_editor_context(prompt, context)
		if text:sub(-1) ~= "\n" then
			text = text .. "\n"
		end
	end

	local session, win = find_agent_session(agent)
	if not session then
		require("codecompanion").cli({ agent = agent })
		session = find_agent_session(agent)
	end
	if session and text then
		session:send(text, { submit = false })
	end
	if win then
		focus_agent_window(win)
	end
end

local function close_agent_tab(agent, bufnr)
	local entry = agent_tabs[agent]
	if not entry or entry.bufnr ~= bufnr or not vim.api.nvim_tabpage_is_valid(entry.tab) then
		return
	end

	if vim.api.nvim_get_current_tabpage() == entry.tab then
		require("config.helpers").close_tab_and_buffers()
	else
		vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(entry.tab))
	end
end

local function open_agent_tab(agent)
	local entry = agent_tabs[agent]
	if entry and vim.api.nvim_tabpage_is_valid(entry.tab) then
		vim.api.nvim_set_current_tabpage(entry.tab)
		focus_agent_window(vim.fn.bufwinid(entry.bufnr))
		return
	end

	local session = require("codecompanion.interactions.cli").create({ agent = agent })
	if not session then
		return
	end

	vim.api.nvim_create_autocmd("TabNew", {
		once = true,
		callback = function()
			vim.t.codecompanion_cli = true
		end,
	})
	vim.cmd("0tabnew")
	local tab = vim.api.nvim_get_current_tabpage()
	local win = vim.api.nvim_get_current_win()
	agent_tabs[agent] = { tab = tab, bufnr = session.bufnr }
	session.ui:show_in_win({ winnr = win })

	vim.api.nvim_create_autocmd("WinClosed", {
		pattern = tostring(win),
		once = true,
		callback = function()
			vim.schedule(function()
				close_agent_tab(agent, session.bufnr)
				if vim.api.nvim_buf_is_valid(session.bufnr) and session.provider:is_running() then
					session:close()
				end
			end)
		end,
	})

	return session
end

local function open_codex_agents(session)
	local buf = session.bufnr
	local deadline = vim.uv.now() + 15000
	local sent_open_key = false

	local function send_next_key()
		if not session.provider:is_running() or not vim.api.nvim_buf_is_loaded(buf) then
			return
		end

		local first_line = math.max(0, vim.api.nvim_buf_line_count(buf) - vim.o.lines)
		local screen = "\n" .. table.concat(vim.api.nvim_buf_get_lines(buf, first_line, -1, false), "\n") .. "\n"

		local trust_prompt = screen:find("\n *Folder access")
			or screen:find("Do you trust the contents of this directory?", 1, true)
		local update_prompt = screen:find("Update available", 1, true)
			and screen:find("Skip until next version", 1, true)

		if trust_prompt or update_prompt then
			deadline = vim.uv.now() + 15000
			vim.defer_fn(send_next_key, 250)
			return
		end
		if vim.uv.now() >= deadline then
			return
		end

		local menu_open = screen:find("\n *Agent command center") or screen:find("\n *Command Center")
		if sent_open_key and menu_open and not screen:find("Loading [^\n]*tasks") then
			vim.api.nvim_chan_send(vim.bo[buf].channel, "\27[C") -- Right Arrow
			return
		end

		-- The startup preview shows "for shortcuts" before the composer accepts input.
		local input = screen:match(".*\n *› *(.-) *\n")
		if
			not sent_open_key
			and screen:find("← for agents", 1, true)
			and (input == "" or input == "Ask Codex to do anything")
		then
			vim.api.nvim_chan_send(vim.bo[buf].channel, "\27[D") -- Left Arrow
			sent_open_key = true
		end

		vim.defer_fn(send_next_key, 50)
	end

	send_next_key()
end

return {
	"olimorris/codecompanion.nvim",
	version = vim.fn.has("nvim-0.12") == 0 and "^19.0.0" or "^20.0.0",
	dependencies = {
		"nvim-lua/plenary.nvim",
		"nvim-treesitter/nvim-treesitter",
		"j-hui/fidget.nvim",
		"OXY2DEV/markview.nvim",
	},
	cmd = {
		"CodeCompanion",
		"CodeCompanionChat",
		"CodeCompanionActions",
		"CodeCompanionCmd",
		"CodeCompanionCLI",
	},
	keys = {
		{
			"<leader>tc",
			function()
				local session = open_agent_tab("codex")
				if session then
					open_codex_agents(session)
				end
			end,
			mode = "n",
			desc = "Open or focus Codex CLI tab",
		},
		{
			"<leader>CC",
			function()
				open_agent("codex")
			end,
			mode = "n",
			desc = "Codex CLI",
		},
		{
			"<leader>cc",
			function()
				local bufnr = vim.api.nvim_get_current_buf()
				local filepath = vim.api.nvim_buf_get_name(bufnr)

				if filepath == "" or vim.bo[bufnr].buftype ~= "" then
					open_agent("codex")
				else
					local filename = vim.fn.fnamemodify(filepath, ":.")
					open_agent("codex", ("- Selected file @%s"):format(filename))
				end
			end,
			mode = "n",
			desc = "Codex CLI (current file)",
		},
		{
			"<leader>CC",
			"<cmd>CodeCompanion<cr>",
			mode = "v",
			desc = "AI prompt",
		},
		{
			"<leader>cc",
			function()
				open_agent("codex", "")
			end,
			mode = "v",
			desc = "Prompt Codex with selection",
		},
	},
	config = function()
		require("codecompanion").setup({
			interactions = {
				cli = {
					agent = "codex",
					agents = {
						codex = {
							cmd = "codex",
							args = {},
							description = "OpenAI Codex CLI",
							provider = "terminal",
						},
					},
					opts = {
						auto_insert = false,
						reload = true,
					},
				},
				chat = {
					adapter = "http_api",
				},
				cmd = {
					adapter = "http_api",
				},
				inline = {
					adapter = "http_api",
				},
				background = {
					adapter = "http_api",
				},
			},
			adapters = {
				http = {
					http_api = function()
						return require("codecompanion.adapters").extend("openai", {
							name = "http_api",
							formatted_name = "HTTP API",
							url = "http://127.0.0.1:11434/v1/chat/completions",
							schema = {
								model = {
									default = "default",
								},
							},
						})
					end,
				},
			},
			display = {
				chat = {
					window = {
						layout = "vertical",
						position = "right",
						width = 48,
						opts = {
							number = false,
							relativenumber = false,
							wrap = true,
							signcolumn = "no",
						},
					},
				},
			},
		})

		local cli_group = vim.api.nvim_create_augroup("dotfiles.codecompanion.cli", { clear = true })
		vim.api.nvim_create_autocmd("User", {
			group = cli_group,
			pattern = "CodeCompanionCLICreated",
			callback = function(event)
				local session = require("codecompanion.interactions.cli").last_cli()
				if session and session.bufnr == event.data.bufnr then
					agent_sessions[session.bufnr] = session
				end
			end,
		})
		vim.api.nvim_create_autocmd("User", {
			group = cli_group,
			pattern = "CodeCompanionCLIOpened",
			callback = function(event)
				if vim.api.nvim_get_current_buf() == event.data.bufnr then
					vim.cmd.startinsert()
				end
			end,
		})

		-- Schedule the tab close before CodeCompanion schedules deletion of the terminal buffer.
		vim.api.nvim_create_autocmd("TermClose", {
			group = cli_group,
			callback = function(event)
				local session = agent_sessions[event.buf]
				if session then
					vim.schedule(function()
						close_agent_tab(session.agent_name, session.bufnr)
					end)
				end
			end,
		})

		vim.api.nvim_create_autocmd("FileType", {
			pattern = { "codecompanion" },
			callback = function()
				vim.cmd("Markview attach")
			end,
		})

		local spinner = {
			completed = "Completed",
			error = "Error",
			cancelled = "Cancelled",
		}

		local function format_adapter(adapter)
			local parts = { adapter.formatted_name }
			if adapter.model and adapter.model ~= "" then
				table.insert(parts, "(" .. adapter.model .. ")")
			end
			return table.concat(parts, " ")
		end

		local function codecompanion_spinner()
			local ok, progress = pcall(require, "fidget.progress")
			if not ok then
				return
			end

			spinner.handles = {}

			local group = vim.api.nvim_create_augroup("dotfiles.codecompanion.spinner", { clear = true })

			vim.api.nvim_create_autocmd("User", {
				pattern = "CodeCompanionRequestStarted",
				group = group,
				callback = function(args)
					local handle = progress.handle.create({
						title = "",
						message = "Processing...",
						lsp_client = {
							name = format_adapter(args.data.adapter),
						},
					})
					spinner.handles[args.data.id] = handle
				end,
			})

			vim.api.nvim_create_autocmd("User", {
				pattern = "CodeCompanionRequestFinished",
				group = group,
				callback = function(args)
					local handle = spinner.handles[args.data.id]
					spinner.handles[args.data.id] = nil

					if handle then
						if args.data.status == "success" then
							handle.message = spinner.completed
						elseif args.data.status == "error" then
							handle.message = spinner.error
						else
							handle.message = spinner.cancelled
						end
						handle:finish()
					end
				end,
			})
		end

		codecompanion_spinner()
	end,
}
