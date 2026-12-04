# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Monograph resource thumbnails', type: :view do
  let(:document) { SolrDocument.new(id: '999999999', title_tesim: ['Resource']) }
  let(:presenter) do
    instance_double(Hyrax::FileSetPresenter, id: '999999999', browser_cache_breaker: '123',
                                             alt_text: ['A "quoted" description'], external_resource?: false,
                                             svgicon_type: 'svgicon/image.svg', svgicon_alt: 'Image File Icon')
  end
  let(:thumbnail) { double('thumbnail', exists?: true) }
  let(:document_presenter) { double('document presenter', thumbnail: thumbnail) }

  before do
    allow(Hyrax::FileSetPresenter).to receive(:new).and_return(presenter)
    allow(view).to receive(:document_presenter).and_return(document_presenter)
    allow(view).to receive(:document_counter_with_offset) { |counter| counter }
    search_state = double('search state', url_for_document: '/resource')
    view.define_singleton_method(:search_state) { search_state }
    allow(view).to receive(:render_markdown).and_return('Resource')
    allow(thumbnail).to receive(:thumbnail_tag) do |options, _url_options|
      view.image_tag('/downloads/999999999?file=thumbnail', options)
    end
  end

  %w[thumbnail_list_file_set index_gallery_file_set].each do |partial|
    context partial do
      it 'passes loading and escaped alternative text through each thumbnail path' do
        [
          [true, false, '/image-service/999999999123/full/200,/0/default.png', 'A "quoted" description'],
          [false, true, 'svgicon/image', 'Image File Icon'],
          [false, false, '/downloads/999999999?file=thumbnail', 'A "quoted" description']
        ].each do |riiif, svg, src, alt|
          allow(presenter).to receive_messages(use_riiif_for_icon?: riiif, use_svgicon?: svg)
          [0, 4].each do |counter|
            html = render partial: "monograph_catalog/#{partial}", locals: { document: document, document_counter: counter }
            image = Nokogiri::HTML.fragment(html).at_css('img')
            expect(image['src']).to include(src)
            expect(image['alt']).to eq(alt)
            expect(image['loading']).to eq(counter.zero? ? 'eager' : 'lazy')
          end
        end
      end
    end
  end
end
