local M = {}
local cancel_highlights = {}
local method = "textDocument/documentHighlight"

local function position(client)
    return vim.lsp.util.make_position_params(0, client.offset_encoding)
end

local function has_other_provider(bufnr, departing_id)
    -- LspDetach runs before Neovim removes the departing client.
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, method = method })) do
        if client.id ~= departing_id then
            return true
        end
    end
    return false
end

function M.attach(bufnr)
    if cancel_highlights[bufnr] then
        cancel_highlights[bufnr]()
        return
    end

    local group = vim.api.nvim_create_augroup("LspHighlight" .. bufnr, { clear = true })
    local timer = assert(vim.uv.new_timer())
    local generation = 0
    local cancel_requests

    local function cancel()
        generation = generation + 1
        timer:stop()
        if cancel_requests then
            cancel_requests()
            cancel_requests = nil
        end
    end
    cancel_highlights[bufnr] = cancel

    local request = vim.schedule_wrap(function(current)
        if current ~= generation or vim.api.nvim_get_current_buf() ~= bufnr then
            return
        end

        local function on_result(err, result, ctx)
            -- A server can still reply after cancellation.
            if current ~= generation then
                return
            end
            local client = vim.lsp.get_client_by_id(ctx.client_id)
            if client then
                local handler = client.handlers[method] or vim.lsp.handlers[method]
                handler(err, result, ctx)
            end
        end

        local _, stop = vim.lsp.buf_request(bufnr, method, position, on_result, function() end)
        cancel_requests = stop
    end)

    local function on_timeout()
        request(generation)
    end

    local function clear()
        cancel()
        vim.lsp.util.buf_clear_references(bufnr)
    end

    vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "TextChanged", "TextChangedI" }, {
        group = group,
        buffer = bufnr,
        callback = function()
            clear()
            timer:start(200, 0, on_timeout)
        end,
    })
    vim.api.nvim_create_autocmd({ "BufLeave", "InsertLeave", "LspDetach", "BufWipeout" }, {
        group = group,
        buffer = bufnr,
        callback = function(args)
            clear()
            if
                args.event == "BufWipeout"
                or (args.event == "LspDetach" and not has_other_provider(bufnr, args.data.client_id))
            then
                timer:close()
                cancel_highlights[bufnr] = nil
                vim.api.nvim_del_augroup_by_id(group)
            end
        end,
    })
end

return M
