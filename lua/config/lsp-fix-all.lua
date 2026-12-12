local fix_all_kind = "source.fixAll"

local function is_fix_all(action)
    local kind = action.kind
    return not action.disabled
        and type(kind) == "string"
        and (kind == fix_all_kind or vim.startswith(kind, fix_all_kind .. "."))
end

local function collect_actions(bufnr, results)
    local actions = {}
    for id, response in pairs(results) do
        local client = vim.lsp.get_client_by_id(id)
        if client then
            local can_resolve = client:supports_method("codeAction/resolve", bufnr)
            for _, action in ipairs(response.result or {}) do
                if is_fix_all(action) and (action.edit or action.command or can_resolve) then
                    table.insert(actions, { client = client, action = action, can_resolve = can_resolve })
                end
            end
        end
    end
    return actions
end

local function apply_actions(bufnr, actions)
    local applied = 0
    for _, item in ipairs(actions) do
        local action, client = item.action, item.client
        if action and not action.disabled and (action.edit or action.command) then
            if action.edit then
                vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
            end
            if action.command then
                local command = type(action.command) == "table" and action.command or action
                client:exec_cmd(command, { bufnr = bufnr })
            end
            applied = applied + 1
        end
    end
    vim.notify(string.format("Applied %d LSP fix-all actions", applied), vim.log.levels.INFO)
end

local function resolve_actions(bufnr, actions)
    local pending = #actions
    local function done()
        pending = pending - 1
        if pending == 0 then
            apply_actions(bufnr, actions)
        end
    end

    -- Resolve in parallel, then apply in the original order.
    for _, item in ipairs(actions) do
        local action = item.action
        if not item.can_resolve or type(action.command) == "string" or (action.edit and action.command) then
            done()
        else
            local sent = item.client:request("codeAction/resolve", action, function(err, resolved)
                if not err then
                    item.action = resolved
                end
                done()
            end, bufnr)
            if not sent then
                done()
            end
        end
    end
end

return function()
    local bufnr = vim.api.nvim_get_current_buf()
    local last_row = vim.api.nvim_buf_line_count(bufnr) - 1
    local last_line = vim.api.nvim_buf_get_lines(bufnr, -2, -1, true)[1]
    local range = vim.range(bufnr, 0, 0, last_row, #last_line)
    local document = vim.lsp.util.make_text_document_params(bufnr)
    local context = {
        diagnostics = vim.lsp.diagnostic.from(vim.diagnostic.get(bufnr)),
        only = { fix_all_kind },
    }

    vim.lsp.buf_request_all(bufnr, "textDocument/codeAction", function(client)
        return { textDocument = document, range = range:to_lsp(client.offset_encoding), context = context }
    end, function(results)
        local actions = collect_actions(bufnr, results)
        if #actions == 0 then
            vim.notify("No LSP fix-all actions in current buffer", vim.log.levels.INFO)
            return
        end
        resolve_actions(bufnr, actions)
    end)
end
