-- ~/.config/nvim/lua/gruvw/plugins/git.lua

-- Wrap deleted lines in gitsigns inline diff (virtual lines never wrap, their end was cut at the window edge)
-- Patches gitsigns internals, check here first if the inline diff breaks after an update
local function wrap_deleted_lines()
  local virt = require("gitsigns.render.virt")
  local preview = require("gitsigns.deleted_preview")
  local unified = require("gitsigns.unified")
  local render, place, reveal = virt.render, preview.place_inline_preview_lines, unified.reveal
  local win = nil -- window being rendered, nil when it should not wrap

  -- Splits one deleted line into rows of `width` cells
  local function wrap_line(line, opts, width)
    local text_width = vim.fn.strdisplaywidth(line.text)
    -- Padding is always the last chunk, rows are filled from it
    local chunks = render({ line }, vim.tbl_extend("force", opts, {
      pad_width = text_width + width,
      prefix = false,
    }))[1]
    local pad_hl = chunks[#chunks][2]

    -- Same indent as the line on the following rows
    local indent = 0
    if vim.wo[win].breakindent then
      indent = vim.fn.strdisplaywidth(line.text:match("^%s*"))
      indent = math.max(math.min(indent, width - 20), 0)
    end

    local rows, row, row_width = {}, {}, 0
    local function new_row()
      rows[#rows + 1] = row
      row, row_width = {}, indent
      virt.add_chunk(row, (" "):rep(indent), pad_hl)
    end

    local tabstop = vim.bo[vim.api.nvim_win_get_buf(win)].tabstop
    local col = 0 -- in the unwrapped line
    for _, chunk in ipairs(chunks) do
      for _, char in ipairs(vim.fn.split(chunk[1], "\\zs")) do
        if char == "\t" then
          char = (" "):rep(tabstop - col % tabstop)
        end
        -- Tabs can be split between rows, other characters can not
        for _, cell in ipairs(char:match("^ +$") and vim.split(char, "") or { char }) do
          local cell_width = cell:match("^[ -~]$") and 1 or vim.fn.strdisplaywidth(cell)
          if row_width + cell_width > width then
            virt.add_chunk(row, (" "):rep(width - row_width), pad_hl)
            if col >= text_width then
              rows[#rows + 1] = row
              return rows
            end
            new_row()
          end
          virt.add_chunk(row, cell, chunk[2])
          row_width = row_width + cell_width
          col = col + cell_width
        end
      end
    end
    rows[#rows + 1] = row
    return rows
  end

  -- Lines are rendered on every redraw, only wrap them again when the layout changes
  local cache = setmetatable({}, { __mode = "k" })
  local function cached_wrap_line(line, opts, width)
    local tabstop = vim.bo[vim.api.nvim_win_get_buf(win)].tabstop
    local key = table.concat({ width, tabstop, tostring(vim.wo[win].breakindent) }, " ")
    if not cache[line] or cache[line].key ~= key then
      cache[line] = { key = key, rows = wrap_line(line, opts, width) }
    end
    return cache[line].rows
  end

  virt.render = function(lines, opts)
    local width = win and vim.api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff or 0
    if width < 1 then
      return render(lines, opts)
    end

    local virt_lines = {}
    for i, line in ipairs(lines) do
      local prefix = opts.prefix and opts.prefix(i, line) or {}
      for _, row in ipairs(cached_wrap_line(line, opts, width)) do
        virt_lines[#virt_lines + 1] = vim.list_extend(vim.deepcopy(prefix), row)
        -- Line number only on the first row
        for _, chunk in ipairs(prefix) do
          chunk[1] = (" "):rep(vim.fn.strdisplaywidth(chunk[1]))
        end
      end
    end
    return virt_lines
  end

  preview.place_inline_preview_lines = function(bufnr, ns, hunk, staged, opts)
    win = opts and opts.win and vim.wo[opts.win].wrap and opts.win or nil
    local ok, result = pcall(place, bufnr, ns, hunk, staged, opts)
    win = nil
    if not ok then
      error(result, 0)
    end
    return result
  end

  -- Deleted lines above the first line: also scroll to the additional rows
  unified.reveal = function(winid)
    winid = winid or vim.api.nvim_get_current_win()
    reveal(winid)
    local view = unified.get_view(winid)
    local first = view and view.hunks and view.hunks[1]
    if first and first.added.start <= 1 and first.removed.count > 0 then
      vim.api.nvim_win_call(winid, function()
        local rows = vim.api.nvim_win_text_height(winid, { start_row = 0, end_row = 0 }).fill
        if rows > first.removed.count and vim.fn.line(".") == 1 and vim.fn.line("w0") == 1 then
          vim.cmd.normal({ (rows - first.removed.count) .. "\25", bang = true })
        end
      end)
    end
  end
end

return {
  {
    -- https://github.com/tpope/vim-fugitive
    "tpope/vim-fugitive",
    event = "VeryLazy",
  },

  {
    -- https://github.com/tpope/vim-rhubarb
    "tpope/vim-rhubarb",
    dependencies = {
      "tpope/vim-fugitive",
    },
    event = "VeryLazy",
  },

  {
    -- https://github.com/lewis6991/gitsigns.nvim
    "lewis6991/gitsigns.nvim",
    config = function()
      require("gitsigns").setup({
        current_line_blame_formatter = '<author> - <author_time:%Y_%m_%d> <author_time:%H:%M> - <summary>',
        current_line_blame_opts = {
          delay = 300,
        },
      })

      wrap_deleted_lines()
    end,
  },
}
