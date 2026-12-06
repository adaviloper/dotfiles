local function select_template(template)
  return function ()
    vim.lsp.buf.code_action({
      filter = function (ca)
        if ca.command ~= nil and ca.command.title ~= nil then
          if ca.command.title:find(template) then
            return true
          end
        end
        return false
      end,
      apply = true
    })
  end
end

local function auto_select_template()
  vim.lsp.buf.code_action({
    filter = function (ca)
      if ca.command ~= nil and ca.command.title ~= nil then
        local file = vim.fn.expand("%:p:.")
        for _, type in ipairs({ 'Feature', 'Unit', 'Job', 'Listener', 'Model' }) do
          if file:find(type) then
            return ca.command.title:find(type) ~= nil
          end
        end
        if ca.command.title:find('default') then
          return true
        end
      end
      return false
    end,
    apply = true
  })
end

-- Apply every `source.organizeImports` action for the whole buffer, one at a time.
-- Some servers (e.g. phpantom) only offer these when the range covers the imports, and
-- split the work into several actions ("Remove all unused imports", "Sort use statements")
-- whose edits are computed against the same text, so re-request after each one.
local function organize_imports()
  local bufnr = vim.api.nvim_get_current_buf()
  local applied = {}

  for _ = 1, 5 do
    local last = vim.api.nvim_buf_line_count(bufnr) - 1
    local params = {
      textDocument = vim.lsp.util.make_text_document_params(bufnr),
      range = {
        start = { line = 0, character = 0 },
        ["end"] = { line = last, character = #vim.api.nvim_buf_get_lines(bufnr, last, last + 1, false)[1] },
      },
      context = { only = { "source.organizeImports" }, diagnostics = {} },
    }

    local pending
    for client_id, response in pairs(vim.lsp.buf_request_sync(bufnr, "textDocument/codeAction", params, 2000) or {}) do
      for _, action in ipairs(response.result or {}) do
        if not applied[action.title] then
          pending = { client = vim.lsp.get_client_by_id(client_id), action = action }
          break
        end
      end
      if pending then break end
    end

    if not pending then break end

    local client, action = pending.client, pending.action
    applied[action.title] = true

    if type(action.command) == "string" then
      -- A bare Command, not a CodeAction
      client:exec_cmd(action, { bufnr = bufnr })
    else
      if not action.edit and client:supports_method("codeAction/resolve") then
        local resolved = client:request_sync("codeAction/resolve", action, 2000, bufnr)
        action = resolved and resolved.result or action
      end
      if action.edit then
        vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
      end
      if action.command then
        client:exec_cmd(action.command, { bufnr = bufnr })
      end
    end
  end

  if vim.tbl_isempty(applied) then
    vim.notify("No organize imports actions available", vim.log.levels.INFO)
  end
end

return {
  n = {
    gl = { function() vim.diagnostic.open_float() end, desc = "Hover diagnostics" },

    gd = {
      function ()
        -- require('php-dev-tools.go_to').go_to_definition()
        require('telescope.builtin').lsp_definitions()
        vim.cmd('norm zt')
      end,
      desc = "Go to definition",
    },

    -- condition for only server with declaration capabilities
    gD = {
      function()
        vim.lsp.buf.declaration()
      end,
      desc = "Declaration of current symbol",
      cond = "textDocument/declaration",
    },

    ["gr"] = { "<cmd>Telescope lsp_references<cr>", desc = "Go to references" },

    -- this mapping will only be set in buffers with an LSP attached
    K = {
      function()
        vim.lsp.buf.hover()
      end,
      desc = "Hover symbol details",
    },

    -- ["<Leader>lt"] = { name = "PhpActor Templates" },
    --
    -- ["<Leader>lta"] = {
    --   auto_select_template,
    --   desc = 'Auto-generate template for the current file',
    -- },
    --
    -- ["<Leader>ltd"] = {
    --   select_template('default'),
    --   desc = 'Auto-generate template for the current file',
    -- },
    --
    -- ["<Leader>ltt"] = {
    --   select_template('trait'),
    --   desc = 'Auto-generate template for the current file',
    -- },

    ["<Leader>lo"] = {
      function ()
        organize_imports()
      end,
      desc = 'Optimize imports',
    },

    ["<Leader>db"] = { function () require('dap').toggle_breakpoint() end, desc = "Toggle Breakpoint" },

    ["<Leader>lS"] = {
      function()
        require('snacks').picker.lsp_workspace_symbols()
      end,
      desc = "Show workspace symbols"
    },

    ["<Leader>ls"] = {
      function()
        -- phpantom doesn't report local variables; aerial's treesitter outline does
        -- (see queries/php/aerial.scm), so show that in a Snacks picker instead
        if vim.bo.filetype == "php" then
          require("aerial").snacks_picker()
          return
        end

        require("snacks").picker.lsp_symbols({
          filter = {
            default = vim.list_extend(
              vim.deepcopy(require("snacks.picker.config.sources").lsp_symbols.filter.default),
              { "Variable" }
            ),
          }
        })
      end,
      desc = "Show document symbols"
    },
  },
}
