# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'site search partials' do
  let(:search_state) do
    Blacklight::SearchState.new(
      ActionController::Parameters.new(q: 'ignored', f: { 'section_title_sim' => ['One'] }, page: '2', search_field: 'all_fields').to_unsafe_h,
      Blacklight::Configuration.new
    )
  end

  let(:press_presenter) { double('PressPresenter', present?: true, subdomain: 'blue', name: 'Blue Press') }

  before do
    without_partial_double_verification do
      allow(view).to receive(:search_state).and_return(search_state)
      allow(view).to receive(:application_name).and_return('Fulcrum')
    end
    allow(Deprecation).to receive(:warn).and_call_original
  end

  %w[shared/site_search shared/brand_site_search].each do |partial|
    it "#{partial} renders hidden search state without deprecation warnings" do
      render partial: partial, locals: { press_presenter: press_presenter }

      expect(rendered).to have_css('input[type="hidden"][name="f[section_title_sim][]"][value="One"]', visible: false)
      expect(rendered).not_to have_css('input[type="hidden"][name="page"]', visible: false)
      expect(rendered).not_to have_css('input[type="hidden"][name="search_field"]', visible: false)
      expect(Deprecation).not_to have_received(:warn).with(anything, /render_hash_as_hidden_fields/, any_args)
    end
  end
end
