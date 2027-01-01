-- ~/.config/nvim/lua/gruvw/plugins/flutter.lua

return {
  {
    -- https://github.com/nvim-flutter/flutter-tools.nvim
    "nvim-flutter/flutter-tools.nvim",
    ft = { "dart", },
    dependencies = {
      "plenary.nvim",
    },
    config = function()
      require("flutter-tools").setup({
        ui = {
          border = "single",
          notification_style = "native",
        },
        debugger = {
          enabled = false,
          run_via_dap = false,
        },
        lsp = {
          -- dartls registers hover, definition, ... dynamically, only once its startup work is done (seconds on a cold start)
          -- Refusing dynamic registration makes it announce them on attach, early requests then wait for the server
          capabilities = function(capabilities)
            for _, capability in pairs(capabilities.textDocument) do
              if capability.dynamicRegistration then
                capability.dynamicRegistration = false
              end
            end
            return capabilities
          end,
          settings = {
            showTodos = false,
            completeFunctionCalls = true,
            renameFilesWithClasses = "prompt",
            enableSnippets = true,
            updateImportsOnRename = true,
          },
        },
      })
    end
  },
}
