import Config

config :solapi,
  base_url: "https://api.solapi.com",
  timeout: 30_000,
  retry_count: 3

import_config "#{config_env()}.exs"
