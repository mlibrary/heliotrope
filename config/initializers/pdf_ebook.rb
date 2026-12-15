# frozen_string_literal: true

# Use this setup block to configure all options available in PDFEbook.
Rails.application.config.to_prepare do
  PDFEbook.configure do |config|
    config.logger = Rails.logger
  end
end
