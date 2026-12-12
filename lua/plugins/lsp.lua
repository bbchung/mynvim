return {
    {
        "neovim/nvim-lspconfig",
        dependencies = { "mason-org/mason.nvim" },
        config = function()
            local function fix_all()
                require("config.lsp-fix-all")()
            end

            vim.keymap.set({ "n", "v" }, "<leader>x", function()
                local line = vim.api.nvim_win_get_cursor(0)[1] - 1
                local diagnostics = vim.diagnostic.get(0, { lnum = line })
                vim.lsp.buf.code_action({
                    context = {
                        diagnostics = vim.lsp.diagnostic.from(diagnostics),
                        only = { "quickfix" },
                    },
                    apply = true,
                })
            end, { silent = true, desc = "LSP Quick Fix" })
            vim.keymap.set("n", "<leader>X", fix_all, { silent = true, desc = "LSP Fix All" })
            vim.api.nvim_create_user_command(
                "LspFixAll",
                fix_all,
                { desc = "Apply all available LSP fixes in the current buffer" }
            )
            vim.keymap.set("n", "gd", vim.lsp.buf.definition, { desc = "LSP: Go to Definition", silent = true })
            vim.keymap.set("n", "gr", vim.lsp.buf.references, { desc = "LSP: Find References", silent = true })
            vim.keymap.set("n", "<leader>r", vim.lsp.buf.rename, { desc = "LSP: Rename Symbol", silent = true })
            vim.keymap.set("n", "<leader>a", vim.lsp.buf.code_action, { desc = "LSP: Code Action", silent = true })
            vim.keymap.set("n", "<Leader>k", function()
                vim.lsp.buf.format({ async = true })
            end, { silent = true })
            vim.keymap.set("x", "<Leader>k", function()
                -- Leave Visual mode synchronously so the marks describe this selection.
                vim.cmd.normal({ "\27", bang = true })
                local first = vim.api.nvim_buf_get_mark(0, "<")
                local last = vim.api.nvim_buf_get_mark(0, ">")
                if vim.fn.visualmode() == "V" then
                    last[2] = -1
                end
                vim.lsp.buf.format({ range = { start = first, ["end"] = last } })
            end, { silent = true })

            vim.lsp.config("clangd", {
                cmd = {
                    "clangd",
                    "--background-index",
                    "--query-driver=/usr/bin/clang++",
                    "--pch-storage=memory",
                    "--clang-tidy",
                    "--limit-results=0",
                    "--limit-references=0",
                    "--rename-file-limit=0",
                },
            })
            vim.lsp.config("lua_ls", {
                settings = {
                    Lua = {
                        runtime = {
                            version = "LuaJIT", -- Neovim uses LuaJIT
                            path = vim.split(package.path, ";"), -- Lua modules path
                        },
                        workspace = {
                            library = vim.api.nvim_get_runtime_file("", true), -- Neovim runtime API
                        },
                        telemetry = {
                            enable = false, -- disable telemetry
                        },
                    },
                },
            })

            vim.lsp.config("r_language_server", {
                root_dir = function(bufnr, on_dir)
                    local root = vim.fs.root(bufnr, function(name)
                        return name == ".lintr" or name == ".git" or name == "DESCRIPTION" or name:match("%.Rproj$")
                    end)
                    on_dir(root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
                end,
                settings = {
                    r = {
                        lsp = {
                            diagnostics = false,
                            lintr_options = "list(indentation_linter = NULL, line_length_linter = NULL)",
                        },
                    },
                },
            })

            if vim.o.diff then
                return
            end

            vim.api.nvim_create_autocmd("LspAttach", {
                callback = function(args)
                    local client = vim.lsp.get_client_by_id(args.data.client_id)
                    if not client then
                        return
                    end

                    if client:supports_method("textDocument/documentHighlight", args.buf) then
                        require("config.lsp-highlight").attach(args.buf)
                    end

                    if client.name == "clangd" then
                        vim.api.nvim_buf_create_user_command(args.buf, "A", "LspClangdSwitchSourceHeader", {})
                    end
                end,
            })

            vim.lsp.enable({
                "clangd",
                "pyright",
                "ruff",
                "r_language_server",
                "lua_ls",
                "bashls",
                "cmake",
                "yamlls",
                "jsonls",
            })
        end,
    },
    {
        "mason-org/mason.nvim",
        opts = {},
    },
    {
        "mason-org/mason-lspconfig.nvim",
        dependencies = { "neovim/nvim-lspconfig", "mason-org/mason.nvim" },
    },
}
