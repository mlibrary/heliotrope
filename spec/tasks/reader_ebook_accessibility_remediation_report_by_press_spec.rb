# frozen_string_literal: true

require 'rails_helper'
require 'rake'
require 'tmpdir'

RSpec.describe Rake::Task, 'heliotrope:reader_ebook_accessibility_remediation_report_by_press' do
  let(:task) { described_class['heliotrope:reader_ebook_accessibility_remediation_report_by_press'] }

  around do |example|
    original_application = Rake.application
    Rake.application = Rake::Application.new
    described_class.define_task(:environment)
    load Rails.root.join('lib', 'tasks', 'quality_control', 'accessibility_remediation', 'reader_ebook_accessibility_remediation_report_by_press.rake')
    example.run
  ensure
    Rake.application = original_application
  end

  it 'includes and reports PDF accessibility metadata for PDF reader ebooks' do
    output_directory = Dir.mktmpdir
    press = instance_double(Press, subdomain: 'testpress', parent_id: nil)
    pdf_representative = instance_double(FeaturedRepresentative, kind: 'pdf_ebook', file_set_id: 'pdf1')
    solr_doc = SolrDocument.new(
      'id' => 'mono1',
      'press_tesim' => 'testpress',
      'pdf_a11y_document_type_ssi' => 'scanned_ocr',
      'pdf_a11y_screen_reader_friendly_ssi' => 'yes',
      'pdf_a11y_accessibility_feature_ssim' => ['Bookmarks', 'Tagged structure'],
      'pdf_a11y_access_mode_ssim' => ['textual', 'visual'],
      'pdf_a11y_access_mode_sufficient_ssim' => ['textual'],
      'pdf_a11y_conforms_to_ssi' => 'PDF/UA-1'
    )
    requested_fields = nil
    allow(Press).to receive(:find_by).with(subdomain: 'testpress').and_return(press)
    allow(FeaturedRepresentative).to receive(:where) do |_args = nil, **options|
      case options[:kind]
      when ['audiobook', 'epub', 'pdf_ebook', 'mobi'], 'pdf_ebook'
        [pdf_representative]
      else
        []
      end
    end
    allow(ActiveFedora::SolrService).to receive(:query) do |_query, **options|
      if options[:fl]&.include?('pdf_a11y_document_type_ssi')
        requested_fields = options[:fl]
        [solr_doc]
      elsif options[:fl] == ['page_count_tesim']
        [{ 'page_count_tesim' => ['30'] }]
      else
        []
      end
    end
    allow(ActiveRecord::Base.connection).to receive(:exec_query).and_return(instance_double(ActiveRecord::Result, rows: []))

    exporter = instance_double(Export::Exporter, monograph_row: ['monograph metadata'])
    allow(exporter).to receive(:write_csv_header_rows) { |headers| headers << ['Monograph Metadata'] }
    allow(Export::Exporter).to receive(:new).with('mono1', :monograph).and_return(exporter)

    task.invoke(output_directory, 'testpress')

    csv_path = Dir.glob(File.join(output_directory, '*.csv')).first
    row = CSV.read(csv_path, headers: true).first

    expect(requested_fields).to include(
      'pdf_a11y_document_type_ssi',
      'pdf_a11y_accessibility_summary_ssi',
      'pdf_a11y_accessibility_feature_ssim',
      'pdf_a11y_accessibility_hazard_ssim',
      'pdf_a11y_access_mode_ssim',
      'pdf_a11y_access_mode_sufficient_ssim',
      'pdf_a11y_screen_reader_friendly_ssi',
      'pdf_a11y_conforms_to_ssi',
      'pdf_a11y_certified_by_ssi',
      'pdf_a11y_certifier_credential_ssi'
    )
    expect(row['Fulcrum Reader Ebook Format']).to eq('PDF')
    expect(row['Screen Reader Friendly']).to eq('yes')
    expect(row['EPUB Version / PDF Document Type']).to eq('scanned_ocr')
    expect(row['Accessibility Features']).to eq('Bookmarks; Tagged structure')
    expect(row['Access Modes Sufficient']).to eq('textual')
    expect(row['Access Modes']).to eq('textual; visual')
    expect(row['Accessibility Conformance']).to eq('PDF/UA-1')
  ensure
    FileUtils.remove_entry(output_directory) if output_directory && File.exist?(output_directory)
  end
end
