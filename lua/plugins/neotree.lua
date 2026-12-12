local uri_from_fname = vim.uri and vim.uri.from_fname or vim.uri_from_fname

return {
	{
		"nvim-neo-tree/neo-tree.nvim",
		branch = "v3.x",
		dependencies = {
			"nvim-lua/plenary.nvim",
			"MunifTanjim/nui.nvim",
			"nvim-tree/nvim-web-devicons", -- optional, but recommended
		},
		lazy = false, -- neo-tree will lazily load itself
		opts = {
			sources = {
				"filesystem",
				"buffers",
				"git_status",
				"document_symbols",
			},
			close_if_last_window = false,
			sort_case_insensitive = true,
			source_selector = {
				winbar = true,
				statusline = false,
				sources = {
					{ source = "filesystem", display_name = "Files" },
					{ source = "document_symbols", display_name = "Symbols" },
					{ source = "buffers", display_name = "Buffers" },
					{ source = "git_status", display_name = "Git" },
				},
			},
			filesystem = {
				window = {
					mappings = {
						["F"] = (vim.fn.has("macunix") == 1 or vim.fn.has("linux") == 1) and {
							function(state)
								local node = state.tree:get_node()
								local path = node and node.path

								if not path then
									return
								end

								local function notify_failure()
									vim.notify("Could not reveal in file manager: " .. path, vim.log.levels.ERROR)
								end

								local function run_file_manager(command, on_failure)
									local on_exit = vim.schedule_wrap(function(result)
										if result.code ~= 0 then
											on_failure()
										end
									end)
									local started = pcall(
										vim.system,
										command,
										{ detach = true, stdout = false, stderr = false },
										on_exit
									)
									if not started then
										on_failure()
									end
								end

								if vim.fn.has("macunix") == 1 then
									run_file_manager({ "/usr/bin/open", "-R", path }, notify_failure)
									return
								end

								local function open_parent()
									run_file_manager({ "xdg-open", vim.fs.dirname(path) }, notify_failure)
								end

								run_file_manager({
									"gdbus",
									"call",
									"--session",
									"--dest",
									"org.freedesktop.FileManager1",
									"--object-path",
									"/org/freedesktop/FileManager1",
									"--method",
									"org.freedesktop.FileManager1.ShowItems",
									("[%q]"):format(uri_from_fname(path)),
									"''",
								}, open_parent)
							end,
							desc = "Reveal in file manager",
						} or nil,
					},
				},
				filtered_items = {
					visible = true,
				},
				follow_current_file = {
					enabled = true,
					leave_dirs_open = false,
				},
			},
			document_symbols = {
				follow_cursor = true,
			},
			default_component_configs = {
				indent = {
					padding = 0,
				},
			},
			window = {
				position = "left",
				width = 40,
			},
		},
		cmd = { "Neotree" },
		keys = {
			{ "<leader>E", "<cmd>Neotree last<cr>", desc = "Focus Neo-tree" },
			{ "<leader>e", "<cmd>Neotree toggle last<cr>", desc = "Toggle Neo-tree" },
		},
	},
}
