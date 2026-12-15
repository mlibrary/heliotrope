# frozen_string_literal: true

require 'rails_helper'
require 'open3'
require 'rbconfig'

RSpec.describe Hyrax::CurationConcern do
  subject(:actor_factory) { described_class.actor_factory }

  describe 'middlewares' do
    subject(:middlewares) { actor_factory.middlewares }

    it do
      expect(middlewares.count).to eq 19
      expect(middlewares[ 0]).to eq Hyrax::Actors::OptimisticLockValidator
      expect(middlewares[ 1]).to eq HeliotropeActor
      expect(middlewares[ 2]).to eq RegisterFileSetDoisActor
      expect(middlewares[ 3]).to eq CreateWithImportFilesActor
      expect(middlewares[ 4]).to eq Hyrax::Actors::CreateWithRemoteFilesActor
      expect(middlewares[ 5]).to eq Hyrax::Actors::CreateWithFilesActor
      expect(middlewares[ 6]).to eq Hyrax::Actors::CollectionsMembershipActor
      expect(middlewares[ 7]).to eq Hyrax::Actors::AddToWorkActor
      expect(middlewares[ 8]).to eq Hyrax::Actors::AttachMembersActor
      expect(middlewares[ 9]).to eq Hyrax::Actors::ApplyOrderActor
      expect(middlewares[10]).to eq Hyrax::Actors::DefaultAdminSetActor
      expect(middlewares[11]).to eq Hyrax::Actors::InterpretVisibilityActor
      expect(middlewares[12]).to eq Hyrax::Actors::TransferRequestActor
      expect(middlewares[13]).to eq Hyrax::Actors::ApplyPermissionTemplateActor
      expect(middlewares[14]).to eq Hyrax::Actors::CleanupFileSetsActor
      expect(middlewares[15]).to eq Hyrax::Actors::CleanupTrophiesActor
      expect(middlewares[16]).to eq FeaturedRepresentativeActor
      expect(middlewares[17]).to eq Hyrax::Actors::FeaturedWorkActor
      expect(middlewares[18]).to eq Hyrax::Actors::ModelActor
      expect(middlewares[19]).to be nil
    end
  end

  describe 'initializer reloading' do
    it 'configures reloadable libraries and registers each actor once after repeated reloads' do
      script = <<~'RUBY'
        require_relative 'config/application'
        Heliotrope::Application.initializer(:enable_spec_reloading, before: :initialize_dependency_mechanism) do |app|
          app.config.cache_classes = false
        end
        Rails.application.initialize!

        references = []
        samples = 3.times.map do |iteration|
          Rails.application.reloader.reload! if iteration.positive?
          references << [EPub, EPub::Publication, PDFEbook, PDFEbook::Publication, Webgl, Webgl::Unity,
                         Greensub, Greensub::Component]
          {
            objects: references.last.map(&:object_id),
            configured: [EPub.configured?, PDFEbook.configured?],
            loggers: [EPub.logger == Rails.logger, PDFEbook.logger == Rails.logger],
            greensub: Greensub.respond_to?(:product_include?),
            fields: METADATA_FIELDS.map { |field| field[:field_name] },
            actors: Hyrax::CurationConcern.actor_factory.middlewares.map(&:name)
          }
        end
        puts "RELOAD_SAMPLES:#{JSON.generate(samples)}"
      RUBY

      stdout, stderr, status = Open3.capture3({ 'RAILS_ENV' => 'test' }, RbConfig.ruby, '-e', script, chdir: Rails.root.to_s)
      expect(status).to be_success, "#{stdout}\n#{stderr}"

      warning = "#{stdout}\n#{stderr}".lines.find { |line| line.include?('Initialization autoloaded') }.to_s
      expect(warning).not_to match(/\b(?:EPub|PDFEbook|Webgl|Greensub|ADMIN_METADATA_FIELDS|METADATA_FIELDS|FILE_SET_FLAG_FIELDS|MONO_FILENAME_FLAG|FIELD_NAME_MAP)\b/)

      samples_line = stdout.lines.find { |line| line.start_with?('RELOAD_SAMPLES:') }
      samples = JSON.parse(samples_line.delete_prefix('RELOAD_SAMPLES:'))
      samples.each do |sample|
        expect(sample['configured']).to eq [true, true]
        expect(sample['loggers']).to eq [true, true]
        expect(sample['greensub']).to be true
        expect(sample['fields']).to include 'Title'
        expect(sample['actors']).to eq samples.first['actors']
        %w[HeliotropeActor RegisterFileSetDoisActor CreateWithImportFilesActor FeaturedRepresentativeActor].each do |actor|
          expect(sample['actors'].count(actor)).to eq 1
        end
      end
      expect(samples.map { |sample| sample['objects'] }.transpose).to all(satisfy { |ids| ids.uniq.size == samples.size })
    end
  end
end
