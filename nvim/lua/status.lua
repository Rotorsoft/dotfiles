local modes = {
  n = { "N", "StModeNormal" },
  i = { "I", "StModeInsert" },
  v = { "V", "StModeVisual" },
  V = { "VL", "StModeVisual" },
  [""] = { "VB", "StModeVisual" },
  c = { "C", "StModeCommand" },
  R = { "R", "StModeReplace" },
  t = { "T", "StModeTerminal" },
}

local function get_hex(group, key)
  local h = vim.api.nvim_get_hl(0, { name = group, link = false })
  return h[key] and string.format("#%06x", h[key]) or nil
end

local function setup_highlights()
  local hl = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  local bg = get_hex("Normal", "bg") or "#1e1e2e"
  local dim = get_hex("Comment", "fg") or "#6c7086"

  -- Fixed mode / status colors (scheme-independent)
  local normal = "#89b4fa"
  local insert = "#a6e3a1"
  local visual = "#fab387"
  local command = "#f9e2af"
  local replace = "#f38ba8"
  local terminal = "#94e2d5"

  hl("StModeNormal", { fg = bg, bg = normal, bold = true })
  hl("StModeInsert", { fg = bg, bg = insert, bold = true })
  hl("StModeVisual", { fg = bg, bg = visual, bold = true })
  hl("StModeCommand", { fg = bg, bg = command, bold = true })
  hl("StModeReplace", { fg = bg, bg = replace, bold = true })
  hl("StModeTerminal", { fg = bg, bg = terminal, bold = true })
  hl("StModeNormalPill", { fg = normal })
  hl("StModeInsertPill", { fg = insert })
  hl("StModeVisualPill", { fg = visual })
  hl("StModeCommandPill", { fg = command })
  hl("StModeReplacePill", { fg = replace })
  hl("StModeTerminalPill", { fg = terminal })

  hl("StGitClean", { fg = insert })
  hl("StGitDirty", { fg = replace })
  hl("StGitAdd", { fg = insert })
  hl("StGitChange", { fg = visual })
  hl("StGitDelete", { fg = replace })

  -- vim.diagnostic.status() uses DiagnosticSign* groups
  hl("DiagnosticSignError", { fg = replace })
  hl("DiagnosticSignWarn", { fg = command })
  hl("DiagnosticSignInfo", { fg = normal })
  hl("DiagnosticSignHint", { fg = terminal })

  hl("StInfo", { fg = dim, bg = "NONE", bold = false })
  hl("StInfoModified", { fg = dim, bg = "NONE", bold = false, italic = true })
end

-- Branch from fugitive, hunk counts from mini.diff
local function git()
  local branch = vim.fn.exists("*FugitiveHead") == 1 and vim.fn.FugitiveHead() or ""
  if branch == "" then return "" end
  local d = vim.b.minidiff_summary or {}
  local add, change, delete = d.add or 0, d.change or 0, d.delete or 0
  local group = (add + change + delete > 0) and "StGitDirty" or "StGitClean"
  local s = "%#" .. group .. "# " .. branch .. "%* "
  if add > 0 then s = s .. "%#StGitAdd#+" .. add .. "%*" end
  if change > 0 then s = s .. "%#StGitChange#~" .. change .. "%*" end
  if delete > 0 then s = s .. "%#StGitDelete#-" .. delete .. "%*" end
  return s
end

local function file(long)
  if vim.fn.expand("%:t") == "" then return "" end
  local group = vim.bo.modified and "StInfoModified" or "StInfo"
  return "%#" .. group .. "#" .. vim.fn.expand(long and "%:~:." or "%:t") .. "%*"
end

local function lsp()
  local names = vim.tbl_map(function(c) return c.name end, vim.lsp.get_clients({ bufnr = 0 }))
  return "%#StInfo#" .. table.concat(names, ",") .. "%*"
end

local function width(s)
  -- strip %= so the fill doesn't count; measure content only
  return vim.api.nvim_eval_statusline((s:gsub("%%=", " ")), { maxwidth = 10000 }).width
end

-- Assemble statusline
local M = {}
function M.statusline()
  local active            = (vim.g.statusline_winid == vim.api.nvim_get_current_win())
  local m                 = modes[vim.fn.mode()]
  local mode_str, mode_hl = m and m[1] or vim.fn.mode(), m and m[2] or "StModeNormal"
  local mode              = "%#" .. mode_hl .. "Pill#%#" .. mode_hl .. "#" .. mode_str .. "%#" .. mode_hl .. "Pill#%*"

  if not active or mode_str == "T" then
    return mode
  end

  local lc = "%#StInfo#%p%% %l:%c%*"
  local d = vim.diagnostic.status()
  if d ~= "" then d = d .. " " end
  local g, l = git(), lsp()

  -- Drop segments until it fits
  local candidates = {
    mode .. " " .. g .. " " .. file(true) .. "%=" .. d .. l .. " " .. lc,
    mode .. " " .. g .. " " .. file(false) .. "%=" .. d .. l .. " " .. lc,
    mode .. " " .. file(false) .. "%=" .. d .. lc,
  }
  for _, s in ipairs(candidates) do
    if width(s) < vim.o.columns then return s end
  end
  return mode .. " " .. file(false) .. "%=" .. lc
end

function M.setup()
  setup_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", { callback = setup_highlights })
  vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, { command = "redrawstatus" })
  vim.api.nvim_create_autocmd("User", {
    pattern = { "MiniDiffUpdated", "FugitiveChanged" },
    command = "redrawstatus",
  })
  vim.o.laststatus = 3 -- globalstatus
  vim.o.statusline = "%!v:lua.require'status'.statusline()"
end

return M
