# frozen_string_literal: true

RSpec.shared_examples 'new reader toolbar interactions' do
  before do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)
  end

  it 'shows keyboard focus indicators on the primary toolbar controls' do
    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="contents"]', wait: 60)
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="search"]')

    focus_state = lambda do
      page.evaluate_script(<<~JS)
        (function() {
          var control = document.activeElement;
          var icon = control.querySelector('i, svg');
          return [
            control.getAttribute('data-toolbar-pinned'),
            control.matches(':focus-visible'),
            !!icon && getComputedStyle(icon).boxShadow !== 'none'
          ];
        })()
      JS
    end

    find('.nm--toolbar [data-toolbar-pinned="contents"]').native.send_keys(:tab)
    expect(focus_state.call).to eq(['search', true, true])

    page.driver.browser.action.key_down(:shift).send_keys(:tab).key_up(:shift).perform
    expect(focus_state.call).to eq(['contents', true, true])
  end

  it 'keeps primary controls visible and exercises the More menu in a compact viewport' do
    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 390,
      height: 320,
      deviceScaleFactor: 1,
      mobile: false
    )

    expect(page).to have_css('#action-more', visible: true, wait: 60)
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="contents"]', visible: :all)
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="search"]', visible: :all)
    expect(page).not_to have_css('#reader-toolbar-more-menu [data-toolbar-pinned="contents"]', visible: :all)
    expect(page).not_to have_css('#reader-toolbar-more-menu [data-toolbar-pinned="search"]', visible: :all)

    find('#action-more').click
    expect(page).to have_css('#reader-toolbar-more-menu', visible: true)
    expect(page.evaluate_script(<<~JS)).to be(true)
      (function() {
        var menu = document.querySelector('#reader-toolbar-more-menu');
        return menu.contains(document.activeElement);
      })()
    JS

    find('#reader-toolbar-more-menu .cozy-control > button', match: :first).click
    expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)
  end
end
