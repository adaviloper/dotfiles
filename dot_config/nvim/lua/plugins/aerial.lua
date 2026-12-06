---@type LazySpec
return {
	"stevearc/aerial.nvim",
	opts = function(_, opts)
		-- Use treesitter for PHP so local variables show up (see queries/php/aerial.scm).
		-- phpantom's document symbols stop at class members.
		opts.backends = {
			["_"] = opts.backends,
			php = { "treesitter" },
		}
	end,
}
