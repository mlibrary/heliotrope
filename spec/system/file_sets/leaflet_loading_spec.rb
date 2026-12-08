# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Leaflet image loading', type: :system, browser: true do
  let(:press) { create(:press) }
  let(:cover) { create(:public_file_set, content: File.open(File.join(fixture_path, 'csv', 'miranda.jpg'))) }
  let(:file_set) { create(:public_file_set, content: File.open(File.join(fixture_path, 'lorum_ipsum_toc_cover.png'))) }
  let(:monograph) { create(:public_monograph, press: press.subdomain, representative_id: cover.id) }

  before do
    stub_out_redis
    monograph.ordered_members << cover << file_set
    monograph.save!
    cover.save!
    file_set.save!
  end

  it 'loads Leaflet for image pages and embeds, but not for monograph pages' do
    visit monograph_catalog_path(monograph)
    expect(page).to have_no_css('script[src*="leaflet_viewer"]', visible: false)
    expect(page.evaluate_script('typeof window.L')).to eq 'undefined'

    page.execute_script("Turbolinks.visit(#{hyrax_file_set_path(file_set).to_json})")
    expect(page).to have_css('#image.leaflet-container')
    expect(page).to have_css('script[src*="leaflet_viewer"][data-turbolinks-track="reload"]', visible: false)
    expect(page).to have_css('.leaflet-control-rotate')

    page.execute_script("Turbolinks.visit(#{monograph_catalog_path(monograph).to_json})")
    expect(page).to have_no_css('script[src*="leaflet_viewer"]', visible: false)
    expect(page.evaluate_script('typeof window.L')).to eq 'undefined'

    visit "/embed?hdl=2027%2Ffulcrum.#{file_set.id}"
    expect(page).to have_css('#image.leaflet-container')
    expect(page).to have_css('.leaflet-control-rotate')
  end
end
