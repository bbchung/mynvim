-- Let Neovim redraw the cursor position without rebuilding every lualine component.
local progress = "%{%line('.') == 1 ? 'Top' : line('.') == line('$') ? 'Bot' : '%2p%%'%}"
local location = "%3l:%-2{charcol('.')}"
local filename = { "filename", path = 1 }

local function setup()
    local lualine = require("lualine")
    local signs = vim.diagnostic.config().signs.text
    local severity = vim.diagnostic.severity
    local counts = {}

    vim.api.nvim_create_autocmd({ "DiagnosticChanged", "BufWipeout" }, {
        callback = function(args)
            counts[args.buf] = nil
        end,
    })

    local function diagnostic_counts()
        local buf = vim.api.nvim_get_current_buf()
        if not counts[buf] then
            -- DiagnosticChanged only reports one namespace, but the statusline shows all of them.
            local total = vim.diagnostic.count(buf)
            counts[buf] = {
                error = total[severity.ERROR],
                warn = total[severity.WARN],
                info = total[severity.INFO],
                hint = total[severity.HINT],
            }
        end
        return counts[buf]
    end

    lualine.setup({
        options = {
            icons_enabled = false,
            globalstatus = false,
            refresh = {
                events = {
                    "WinEnter",
                    "BufEnter",
                    "BufWritePost",
                    "BufFilePost",
                    "DirChanged",
                    "DiagnosticChanged",
                    "SessionLoadPost",
                    "FileChangedShellPost",
                    "VimResized",
                    "WinResized",
                    "FileType",
                    "ModeChanged",
                },
            },
        },
        sections = {
            lualine_b = {
                "branch",
                "diff",
                {
                    "diagnostics",
                    sources = { diagnostic_counts },
                    symbols = {
                        error = signs[severity.ERROR] .. " ",
                        warn = signs[severity.WARN] .. " ",
                        info = signs[severity.INFO] .. " ",
                        hint = signs[severity.HINT] .. " ",
                    },
                },
            },
            lualine_c = { filename },
            lualine_y = { progress },
            lualine_z = { location },
        },
        inactive_sections = {
            lualine_c = { filename },
            lualine_x = { location },
        },
    })
    vim.api.nvim_create_autocmd("OptionSet", {
        pattern = { "modified", "modifiable", "readonly", "fileencoding", "fileformat" },
        callback = function()
            lualine.refresh()
        end,
    })
end

return {
    {
        "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        config = function()
            if vim.v.vim_did_enter == 1 or vim.g.colors_name then
                setup()
            else
                vim.api.nvim_create_autocmd("ColorScheme", { once = true, callback = setup })
            end
        end,
    },
}
