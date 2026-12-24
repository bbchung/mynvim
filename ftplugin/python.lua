-- The built-in Python ftplugin calls has('python3'), which normally starts a probe process.
if vim.g.loaded_python3_provider or vim.g.python3_host_prog or vim.env.VIRTUAL_ENV or vim.env.PYTHONHOME then
    return
end

-- Only skip the probe for the local system-Python symlink with a matching Neovim package.
local python = vim.fn.exepath("python3")
if python ~= vim.fn.expand("~/.local/bin/python3") then
    return
end

local version = (vim.uv.fs_readlink(python) or ""):match("^/usr/bin/(python3%.%d+)$")
if
    version
    and vim.fn.filereadable("/usr/local/lib/" .. version .. "/dist-packages/neovim/__init__.py") == 1
    and vim.fn.executable("pynvim-python") == 0
then
    vim.g.python3_host_prog = python
end
