local map = vim.keymap.set
local function mapn(lhs, rhs, desc, buf)
  map("n", lhs, rhs, { desc = desc, buf = buf, silent = true })
end

mapn("<leader>w", function()
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" then
    vim.notify("Buffer has no name, use :w filename", vim.log.levels.ERROR)
  else
    vim.cmd.write()
  end
end, "Write")
mapn("<leader>x", vim.cmd.bdelete, "Close")
mapn("<leader>q", function() vim.cmd.qa() end, "Quit")

mapn("<Tab>", function() vim.cmd.bn() end, "Next Buffer")
mapn("<S-Tab>", function() vim.cmd.bp() end, "Previous Buffer")

-- Easy terminal escape
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit Terminal Mode", silent = true })

local pick = require("mini.pick")
mapn("<leader><leader>", pick.builtin.files, "Files")
mapn("<leader>b", pick.builtin.buffers, "Buffers")
mapn("<leader>d", vim.diagnostic.open_float, "Diagnostic")
mapn("<leader>e", function() require("mini.files").open(vim.fn.expand("%:p:h")) end, "Explore Here")
mapn("<leader>E", function() require("mini.files").open() end, "Explore All")
mapn("<leader>.", pick.builtin.resume, "Resume")
mapn("<leader>/", pick.builtin.grep, "Grep Pattern")
mapn("<leader>?", pick.builtin.help, "Help")

local extra = require("mini.extra")
mapn("<leader>fG", function() pick.builtin.cli({ command = { 'rg', '--files', '--hidden', '--no-ignore' }, }) end,
  "Grep All (Hidden, No Ignore)")
mapn("<leader>fg", pick.builtin.grep_live, "Grep Tracked Files")
mapn("<leader>fb", extra.pickers.git_branches, "Git Branches")
mapn("<leader>fh", extra.pickers.history, "History")
mapn("<leader>fk", extra.pickers.keymaps, "Keymaps")
mapn("<leader>fm", extra.pickers.marks, "Marks")
mapn("<leader>fo", function() vim.cmd("browse oldfiles") end, "Old Files")
mapn("<leader>fr", extra.pickers.registers, "Registers")
mapn("<leader>fT", extra.pickers.treesitter, "Treesitter")
mapn("<leader>f:", extra.pickers.commands, "Commands")
mapn("<leader>fq", function() extra.pickers.list({ scope = 'quickfix' }) end, "Quickfix List")
mapn("<leader>fl", function() extra.pickers.list({ scope = 'location' }) end, "Location List")
mapn("<leader>fj", function() extra.pickers.list({ scope = 'jump' }) end, "Jump List")
mapn("<leader>fc", function() extra.pickers.list({ scope = 'change' }) end, "Change List")

local diff = require("mini.diff")
mapn("<leader>gd", function() diff.toggle(0) end, "Toggle Diff")
mapn("<leader>go", function() diff.toggle_overlay(0) end, "Toggle Overlay")
mapn("<C-j>", function() diff.goto_hunk('next', { wrap = true }) end, "Next Hunk")
mapn("<C-k>", function() diff.goto_hunk('prev', { wrap = true }) end, "Prev Hunk")

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("MyLspGroup", { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    local bufnr = args.buf

    if client then
      local code_actions = function()
        vim.lsp.buf.code_action({
          apply = false,
          context = {
            only = type(client.server_capabilities.codeActionProvider) == "table"
                and client.server_capabilities.codeActionProvider.codeActionKinds or nil,
            diagnostics = vim.diagnostic.get(bufnr),
          },
          filter = function(action)
            return not action.disabled
          end,
        })
      end

      local function organize_and_format()
        local params = {
          textDocument = vim.lsp.util.make_text_document_params(bufnr),
          range = {
            start = { line = 0, character = 0 },
            ["end"] = { line = vim.api.nvim_buf_line_count(bufnr), character = 0 },
          },
          context = {
            only = { "source.organizeImports" },
            diagnostics = vim.diagnostic.get(bufnr),
            triggerKind = vim.lsp.protocol.CodeActionTriggerKind.Invoked,
          },
        }
        local results = vim.lsp.buf_request_sync(bufnr, "textDocument/codeAction", params, 1000)
        for _, res in pairs(results or {}) do
          for _, action in ipairs(res.result or {}) do
            if action.edit then
              vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
            end
            if action.command then
              client:exec_cmd(action.command, { bufnr = bufnr })
            end
          end
        end
        if client:supports_method("textDocument/formatting") then
          vim.lsp.buf.format { bufnr = bufnr, async = false }
        end
      end

      -- Completion
      if client:supports_method("textDocument/completion") then
        vim.lsp.completion.enable(true, client.id, bufnr, { autotrigger = true })
      end
      if client:supports_method("textDocument/inlineCompletion") then
        vim.lsp.inline_completion.enable(true)
      end

      -- Format on save (one autocmd per buffer+client, even if the client re-attaches)
      if client:supports_method("textDocument/formatting") then
        vim.api.nvim_create_autocmd("BufWritePre", {
          group = vim.api.nvim_create_augroup("LspFormat." .. bufnr .. "." .. client.id, { clear = true }),
          buf = bufnr,
          callback = organize_and_format,
        })
      end

      local p = require("mini.extra").pickers
      mapn("<F2>", vim.lsp.buf.rename, "Rename", bufnr)
      mapn("<F4>", code_actions, "Code Actions", bufnr)
      mapn("<F12>", vim.lsp.buf.definition, "Goto Definition", bufnr)
      mapn("<leader>lf", organize_and_format, "Organize Imports/Format Buffer", bufnr)
      mapn("<leader>ld", function() p.diagnostic() end, "Diagnostics", bufnr)
      mapn("<leader>le", function() p.lsp({ scope = "declaration" }) end, "Declaration", bufnr)
      mapn("<leader>li", function() p.lsp({ scope = "implementation" }) end, "Implementation", bufnr)
      mapn("<leader>lr", function() p.lsp({ scope = "references" }) end, "References", bufnr)
      mapn("<leader>lt", function() p.lsp({ scope = "type_definition" }) end, "Type Definition", bufnr)
      mapn("<leader>ls", function() p.lsp({ scope = "document_symbol" }) end, "Document Symbols", bufnr)
      mapn("<leader>lw", function() p.lsp({ scope = "workspace_symbol" }) end, "Workspace Symbols", bufnr)
    end
  end,
})

-- Clues
local clue = require("mini.clue")
clue.setup({
  triggers = {
    -- Leader triggers
    { mode = "n", keys = "<leader>" },
    { mode = "x", keys = "<leader>" },
    { mode = "v", keys = "<leader>" },
    -- Built-in completion
    { mode = "i", keys = "<C-x>" },
    -- `g` key
    { mode = "n", keys = "g" },
    { mode = "x", keys = "g" },
    -- Marks
    { mode = "n", keys = "'" },
    { mode = "n", keys = "`" },
    { mode = "x", keys = "'" },
    { mode = "x", keys = "`" },
    -- Registers
    { mode = "n", keys = '"' },
    { mode = "x", keys = '"' },
    { mode = "i", keys = "<C-r>" },
    { mode = "c", keys = "<C-r>" },
    -- `z` key
    { mode = "n", keys = "z" },
    { mode = "x", keys = "z" },
    -- Bracketed
    { mode = "n", keys = "[" },
    { mode = "n", keys = "]" },
  },
  clues = {
    clue.gen_clues.builtin_completion(),
    clue.gen_clues.g(),
    clue.gen_clues.marks(),
    clue.gen_clues.registers(),
    clue.gen_clues.z(),
    { mode = "n", keys = "<leader>f", desc = " Find" },
    { mode = "n", keys = "<leader>l", desc = " LSP" },
    { mode = "n", keys = "<leader>g", desc = " Git" },
  },
  window = { config = { width = "auto" }, delay = 0 },
})
-- Ensure triggers on unlisted buffers (e.g. nvim .)
vim.api.nvim_create_autocmd("BufWinEnter", {
  callback = function() clue.ensure_buf_triggers(0) end,
})
