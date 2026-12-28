-- ~/.config/nvim/lua/gruvw/plugins/highlight_undo.lua

return {
  {
    -- https://github.com/tzachar/highlight-undo.nvim
    "tzachar/highlight-undo.nvim",
    -- Attaches on BufEnter: VeryLazy alone is too late for the file nvim was opened with
    event = { "BufReadPre", "BufNewFile", "VeryLazy" },
    config = function()
      require("highlight-undo").setup({
        duration = vim.g.highlight_timout,
        ignore_cb = function(buf)
          local bo = vim.bo[buf]
          -- Setting ignore_cb replaces the plugin's default, so keep its checks:
          -- skip special (nvim-tree, telescope, ...) and non-modifiable buffers
          if bo.buftype ~= "" or not bo.modifiable then
            return true
          end

          local name = vim.api.nvim_buf_get_name(buf)
          return name:match("%.str$") ~= nil
        end,
      })
    end
  },
}
