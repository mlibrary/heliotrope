# frozen_string_literal: true

require 'rails_helper'

# The catalog facets render through Blacklight components rather than the deprecated partial-based helpers
describe 'Catalog facet rendering', type: :feature do
  before { stub_out_redis }

  let(:cover) { create(:public_file_set) }
  let(:monograph) do
    m = build(:public_monograph, title: ['Yellow'], representative_id: cover.id)
    m.ordered_members = [cover, file_set]
    m.save!
    m
  end
  let(:file_set) { create(:public_file_set, keyword: %w[cat Dog elephant lizard monkey Mouse tiger]) }
  let(:emitted) { [] }

  before do
    # Blacklight's components call deprecated helpers inside Deprecation.silence, so only count unsilenced warnings
    allow(Deprecation).to receive(:warn).and_wrap_original do |original, context, message = nil, *rest|
      emitted << message unless context.respond_to?(:silenced?) && context.silenced?
      original.call(context, message, *rest)
    end
  end

  def facet_warnings
    emitted.grep(/has_facet_values|facet_paginator|render_facet_limit|render_facet_partials|facets_from_request|facet_group_names|non-componentized/)
  end

  it 'links to the "more" modal page, which lists all values sorted case-insensitively' do
    visit monograph_catalog_path(id: monograph.id)

    more_link = find('#facet-keyword_sim ul.facet-values li.more_facets_link a.more_facets_link')
    expect(more_link['data-blacklight-modal']).to eq 'trigger'
    expect(more_link[:href]).to include("monograph_id=#{monograph.id}")
    expect(more_link[:href]).to include('/monograph_catalog/facet/keyword_sim')

    visit more_link[:href]

    expect(page).to have_css('[data-blacklight-modal="container"] .facet_extended_list ul.facet-values li', count: 7)
    expect(all('.facet_extended_list ul.facet-values li .facet-label').map(&:text)).to eq %w[cat Dog elephant lizard monkey Mouse tiger]
    expect(page).not_to have_css('.facet_extended_list .more_facets_link')
    expect(facet_warnings).to be_empty
  end

  it 'renders the sidebar without deprecated facet helpers' do
    visit monograph_catalog_path(id: monograph.id)

    expect(page).to have_css('#facets .facet-limit.blacklight-keyword_sim')
    expect(facet_warnings).to be_empty
  end

  it 'renders the press catalog facets without deprecated facet helpers' do
    press = create(:press)
    create_list(:public_monograph, 10, press: press.subdomain, creator: ['creator'])

    visit press_catalog_path(press: press.subdomain)

    expect(page).to have_css('#facets .facet-limit')
    expect(facet_warnings).to be_empty
  end

  context 'in the admin catalog' do
    let(:user) { create(:platform_admin) }

    before do
      monograph
      login_as user
    end

    it 'renders facets without deprecated facet helpers' do
      visit '/admin_catalog'

      expect(page).to have_css('#facets .facet-limit')
      expect(facet_warnings).to be_empty
    end
  end
end
