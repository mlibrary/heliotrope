# frozen_string_literal: true

# Metadata fields define top-level constants rather than a MetadataFields module.
require Rails.root.join('lib', 'metadata_fields').to_s

Rails.application.config.to_prepare do
  require_dependency 'webgl'
end
