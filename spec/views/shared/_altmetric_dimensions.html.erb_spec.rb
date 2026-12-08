# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'shared/_altmetric_dimensions.html.erb' do
  let(:previous_edition) do
    double(isbn_noformat: ['previous-isbn'], doi_path: '10.1234/previous', date_created: [], edition_name: [])
  end
  let(:presenter) do
    double(isbn_noformat: ['current-isbn'], doi: ['10.1234/current'], doi_path: '10.1234/current',
           previous_edition_presenter: previous_edition)
  end

  before { allow(controller).to receive(:controller_name).and_return('monograph_catalog') }

  it 'loads each badge script asynchronously once after both editions of its badges' do
    render partial: 'shared/altmetric_dimensions', locals: { presenter: presenter }
    document = Nokogiri::HTML.fragment(rendered)

    expect(document.css('.altmetric-embed').map { |badge| badge['data-isbn'] }).to eq %w[current-isbn previous-isbn]
    expect(document.css('.__dimensions_badge_embed__').map { |badge| badge['data-doi'] }).to eq %w[10.1234/current 10.1234/previous]
    scripts = document.css('script[src]')
    expect(scripts.map { |script| script['src'] }).to contain_exactly(
      'https://d1bxh8uas1mnw7.cloudfront.net/assets/embed.js', 'https://badge.dimensions.ai/badge.js'
    )
    expect(scripts.all? { |script| script.key?('async') }).to be true
    expect(document.children.index(scripts.first)).to be > document.children.index(document.at_css('.previous-edition-metrics'))
  end

  it 'does not load badge scripts without identifiers' do
    allow(presenter).to receive_messages(isbn_noformat: [], doi: [], previous_edition_presenter: nil)
    render partial: 'shared/altmetric_dimensions', locals: { presenter: presenter }

    expect(Nokogiri::HTML.fragment(rendered).css('script[src]')).to be_empty
  end

  it 'loads Altmetric for a previous edition even when the current edition has no identifiers' do
    allow(presenter).to receive_messages(isbn_noformat: [], doi: [])
    render partial: 'shared/altmetric_dimensions', locals: { presenter: presenter }
    document = Nokogiri::HTML.fragment(rendered)

    expect(document.css('.altmetric-embed').map { |badge| badge['data-isbn'] }).to eq ['previous-isbn']
    expect(document.css('script[src]').map { |script| script['src'] }).to eq ['https://d1bxh8uas1mnw7.cloudfront.net/assets/embed.js']
  end
end
