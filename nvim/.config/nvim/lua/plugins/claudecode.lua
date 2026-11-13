---@type LazySpec
return {
  "coder/claudecode.nvim",
  dependencies = { "folke/snacks.nvim" },
  config = true,
  keys = {
    { "<Leader>a", nil, desc = "AI/Claude Code" },
    { "<Leader>ac", "<Cmd>ClaudeCode<CR>", desc = "Toggle Claude" },
    { "<Leader>af", "<Cmd>ClaudeCodeFocus<CR>", desc = "Focus Claude" },
    { "<Leader>ar", "<Cmd>ClaudeCode --resume<CR>", desc = "Resume Claude" },
    { "<Leader>aC", "<Cmd>ClaudeCode --continue<CR>", desc = "Continue Claude" },
    { "<Leader>am", "<Cmd>ClaudeCodeSelectModel<CR>", desc = "Select Claude model" },
    { "<Leader>ab", "<Cmd>ClaudeCodeAdd %<CR>", desc = "Add current buffer" },
    { "<Leader>as", "<Cmd>ClaudeCodeSend<CR>", mode = "v", desc = "Send to Claude" },
    {
      "<Leader>as",
      "<Cmd>ClaudeCodeTreeAdd<CR>",
      desc = "Add file",
      ft = { "NvimTree", "neo-tree", "oil", "minifiles", "netrw", "snacks_picker_list" },
    },
    { "<Leader>aa", "<Cmd>ClaudeCodeDiffAccept<CR>", desc = "Accept diff" },
    { "<Leader>ad", "<Cmd>ClaudeCodeDiffDeny<CR>", desc = "Deny diff" },
  },
}
