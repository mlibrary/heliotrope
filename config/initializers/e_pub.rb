# frozen_string_literal: true

# Use this setup block to configure all options available in EPub.
Rails.application.config.to_prepare do
  EPub.configure do |config|
    config.logger = Rails.logger
  end
end
