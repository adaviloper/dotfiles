return {
	{
		"ccaglak/phptools.nvim",
		enabled = true,
	},
	-- {
	-- 	"phpactor/phpactor",
	-- },
	{
		"adaviloper/php-dev-tools.nvim",
		-- dir = '~/Code/php-dev-tools.nvim',
		enabled = false,
		-- ft = 'php',
		event = "VeryLazy",
		config = function()
			require("php-dev-tools").setup({
				test_utils = {
					{
						dir = "~/Code/redwood",
						cmd = "dart test",
						group_cmd = "dock ./vendor/bin/phpunit --list-groups",
					},
					{
						dir = "~/Code/apis",
						cmd = "sail test",
						group_cmd = "sail phpunit --group ",
					},
				},
			})
		end,
	},
}
