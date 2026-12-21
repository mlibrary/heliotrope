# frozen_string_literal: true

# Shared by the EPUB and PDF new-reader system specs.
RSpec.shared_examples 'new reader toolbar interactions' do
  before do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)
  end

  it 'shows keyboard focus indicators on the primary toolbar controls' do
    visit epub_path(id: file_set.id)
    expect(page).to have_css(
      '.skip a.sr-only.sr-only-focusable',
      text: 'Skip to book content',
      visible: :all
    )
    expect(page.evaluate_script(<<~JS)).to be(true)
      (function() {
        var link = document.querySelector('.skip a.sr-only.sr-only-focusable');
        var targetSelector = document.getElementById('mainContainer') ? '#mainContainer' : '#reader';
        var target = link && document.querySelector(link.getAttribute('href'));
        return link && link.textContent.trim() === 'Skip to book content' &&
          link.getAttribute('href') === targetSelector && target && target.tabIndex === -1;
      })()
    JS
    page.execute_script("document.querySelector('.skip a.sr-only-focusable').focus()")
    expect(page).to have_css('.skip a.sr-only-focusable:focus', visible: true)
    find('.skip a.sr-only-focusable', visible: true).native.send_keys(:enter)
    expected_target_id = page.evaluate_script("document.getElementById('mainContainer') ? 'mainContainer' : 'reader'")
    expect(page.evaluate_script("document.activeElement.id")).to eq(expected_target_id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('#epub > h1.sr-only', text: monograph.title.first)
    expect(page).to have_css('.nm--toolbar[role="region"]')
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

  it 'scales the Notes icon with its toolbar button' do
    visit epub_path(id: file_set.id)
    page.execute_script(<<~JS)
      var control = document.createElement('div');
      control.id = 'notes-icon-scaling-test';
      control.className = 'cozy-control';
      control.innerHTML = '<button class="button--sm annotation"><i class="fa fa-pencil"></i></button>';
      document.body.appendChild(control);
      control.querySelector('button').style.fontSize = '2em';
    JS

    sizes = page.evaluate_script(<<~JS)
      (function() {
        var button = document.querySelector('#notes-icon-scaling-test button.annotation');
        var icon = button.querySelector('i.fa-pencil');
        return [getComputedStyle(button).fontSize, getComputedStyle(icon).fontSize];
      })()
    JS

    expect(sizes[1]).to eq(sizes[0])
  end

  it 'scales the Citation SVG with its toolbar button' do
    monograph.update!(
      creator: ['Test Author'],
      location: 'Ann Arbor, MI',
      date_created: ['2020'],
      publisher: ['Test Publisher']
    )
    monograph.update_index

    visit epub_path(id: file_set.id)
    expect(page).to have_css('.nm--toolbar', wait: 60)

    dimensions = page.evaluate_script(<<~JS)
      (function() {
        var button = document.querySelector('.nm--toolbar button.cozy-citation');
        if (!button) {
          var control = document.createElement('div');
          control.className = 'cozy-control';
          control.innerHTML = '<button class="button--sm cozy-citation"><span class="cozy-citation-icon">' +
            '<svg width="20" height="20" viewBox="0 0 16 16"></svg></span></button>';
          document.querySelector('.nm--toolbar').appendChild(control);
          button = control.querySelector('button');
        }
        var icon = button.querySelector('.cozy-citation-icon > svg');
        button.style.fontSize = '2em';
        var size = getComputedStyle(button).fontSize;
        var iconStyle = getComputedStyle(icon);
        return [size, iconStyle.width, iconStyle.height];
      })()
    JS

    expect(dimensions[1..2].map(&:to_f)).to eq([dimensions[0].to_f * 1.25] * 2)
  end

  context 'with Hypothesis-enabled content' do
    let(:press) { create(:press, subdomain: 'amherst') }

    it 'moves keyboard focus into the Notes panel when it opens' do
      visit epub_path(id: file_set.id)
      click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
      expect(page).to have_css('.nm--toolbar button.annotation', wait: 60)

      find('.nm--toolbar button.annotation').send_keys(:enter)

      expect(page).to have_css('#hypothesis-panel[aria-hidden="false"]')
      expect(page).to have_css('#hypothesis-panel .modal__close:focus')
    end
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

  # Prevents enlarged text from making the page form collide with the pagination arrows.
  it 'keeps bottom navigation controls from overlapping when text is enlarged' do
    visit epub_path(id: file_set.id)
    expect(page).to have_css('.cozy-control-page-navigation #previous', visible: true, wait: 60)
    expect(page).to have_css('.cozy-control-navigator.initialized', wait: 60)

    page_list_available = page.has_css?('.cozy-page-list-form', visible: true, wait: 0)
    page.execute_script(<<~JS)
      var toolbar = document.querySelector('.cozy-module-bottom');
      toolbar.style.cssText = 'width: 320px; flex: 0 0 320px';
      document.querySelector('.cozy-panel-right').style.fontSize = '200%';
    JS

    layout = page.evaluate_script(<<~JS)
      (function() {
        var toolbar = document.querySelector('.cozy-module-bottom').getBoundingClientRect();
        var row = document.querySelector('.cozy-panel-navigator > .cozy-panel-right');
        var rowRect = row.getBoundingClientRect();
        var controls = Array.from(row.children).filter(function(control) {
          var rect = control.getBoundingClientRect();
          return !control.classList.contains('u-screenreader') && rect.width > 0 && rect.height > 0 &&
            getComputedStyle(control).visibility !== 'hidden';
        });
        var overlaps = [];
        controls.forEach(function(control, index) {
          var rect = control.getBoundingClientRect();
          controls.slice(index + 1).forEach(function(other) {
            var otherRect = other.getBoundingClientRect();
            if (rect.left < otherRect.right - 1 && rect.right > otherRect.left + 1 &&
                rect.top < otherRect.bottom - 1 && rect.bottom > otherRect.top + 1) {
              overlaps.push([control.className, other.className]);
            }
          });
        });
        var form = row.querySelector('form.cozy-page-list-form');
        var formControl = form && form.closest('.cozy-control');
        var formRect = formControl && formControl.getBoundingClientRect();
        var formInput = form && form.querySelector('input[type="text"]');
        var formButton = form && form.querySelector('button');
        var inputRect = formInput && formInput.getBoundingClientRect();
        var buttonRect = formButton && formButton.getBoundingClientRect();
        var formVisible = !!formControl && getComputedStyle(formControl).display !== 'none';
        var formContentFits = !formVisible || (
          inputRect.left >= formRect.left - 1 &&
          inputRect.right <= buttonRect.left + 1 &&
          buttonRect.right <= formRect.right + 1
        );
        return [
          getComputedStyle(row).flexWrap,
          rowRect.right <= toolbar.right + 1,
          overlaps,
          formVisible,
          formInput ? formInput.getBoundingClientRect().width : 0,
          formRect ? formRect.right <= rowRect.right + 1 : true,
          formButton ? formButton.getBoundingClientRect().width : 0,
          formContentFits
        ];
      })()
    JS

    expect(layout[0]).to eq('wrap')
    expect(layout[1]).to be(true)
    expect(layout[2]).to be_empty, layout.inspect
    expect(layout[3]).to eq(page_list_available)
    expect(layout[4]).to be >= 48 if page_list_available
    expect(layout[5]).to be(true)
    expect(layout[6]).to be >= 48 if page_list_available
    expect(layout[7]).to be(true), layout.inspect
  end

  # Prevents the navigator from collapsing beneath enlarged controls.
  it 'wraps the navigator above bottom controls when text is enlarged' do
    visit epub_path(id: file_set.id)
    expect(page).to have_css('.cozy-control-navigator.initialized', wait: 60)
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 1100,
      height: 1200,
      deviceScaleFactor: 1,
      mobile: false
    )
    page.execute_script(<<~JS)
      var toolbar = document.querySelector('.cozy-module-bottom');
      toolbar.style.cssText = 'width: 900px; flex: 0 0 900px';
      document.querySelector('.cozy-panel-navigator').style.fontSize = '200%';
    JS

    layout = page.evaluate_script(<<~JS)
      (function() {
        var toolbarRect = document.querySelector('.cozy-module-bottom').getBoundingClientRect();
        var navigatorRect = document.querySelector('.cozy-control-navigator').getBoundingClientRect();
        var controlsRect = document.querySelector('.cozy-panel-navigator > .cozy-panel-right').getBoundingClientRect();
        return [
          navigatorRect.bottom <= controlsRect.top + 1,
          navigatorRect.right <= toolbarRect.right + 1,
          controlsRect.right <= toolbarRect.right + 1
        ];
      })()
    JS

    expect(layout).to eq([true, true, true]), layout.inspect
  end

  it 'keeps citation and social controls within the left toolbar width around 800px' do
    monograph.update!(
      creator: ['Test Author'],
      location: 'Ann Arbor, MI',
      date_created: ['2020'],
      publisher: ['Test Publisher']
    )
    monograph.update_index

    control_layouts = [810, 800, 790].map do |width|
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: width,
        height: 1200,
        deviceScaleFactor: 1,
        mobile: false
      )
      visit epub_path(id: file_set.id)
      click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
      expect(page).to have_css('.nm--toolbar .cozy-citation', wait: 60)
      expect(page).to have_css('.nm--toolbar .cozy-social-share', wait: 60)

      page.evaluate_script(<<~JS)
        (function() {
          return Array.from(document.querySelectorAll('.nm--toolbar .cozy-citation, .nm--toolbar .cozy-social-share'))
            .map(function(button) {
              var buttonRect = button.getBoundingClientRect();
              var parentRect = button.closest('.cozy-control').getBoundingClientRect();
              return [
                button.classList.contains('cozy-citation') ? 'citation' : 'social',
                parentRect.width,
                buttonRect.width,
                Math.abs((buttonRect.left + buttonRect.width / 2) - (parentRect.left + parentRect.width / 2)),
                getComputedStyle(button).fontSize,
                button.querySelector('svg, i') &&
                  getComputedStyle(button.querySelector('svg, i')).fontSize
              ];
            });
        })()
      JS
    end

    expect(control_layouts.first.map(&:first)).to contain_exactly('citation', 'social')
    expect(control_layouts.drop(1)).to all(eq(control_layouts.first))
    expect(control_layouts.flatten(1).map { |control| control[1] }).to all(be <= 54)
    expect(control_layouts.flatten(1).map { |control| control[3] }).to all(be < 1)
  end

  # Prevents enlarged toolbar buttons from protruding beyond their gray rail.
  it 'widens the toolbar rail to contain enlarged buttons' do
    visit epub_path(id: file_set.id)
    control = '.nm--toolbar [data-toolbar-pinned="contents"]'
    expect(page).to have_css(control, wait: 60)

    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 810,
      height: 1200,
      deviceScaleFactor: 1,
      mobile: false
    )
    page.execute_script("document.querySelector('.nm--toolbar [data-toolbar-pinned=\"contents\"]').style.fontSize = '200%'")

    dimensions = page.evaluate_script(<<~JS)
      (function() {
        var toolbar = document.querySelector('.nm--toolbar').getBoundingClientRect();
        var button = document.querySelector('.nm--toolbar [data-toolbar-pinned="contents"]').getBoundingClientRect();
        var reader = document.querySelector('.nm--reader').getBoundingClientRect();
        return [
          toolbar.width,
          button.right <= toolbar.right + 1,
          toolbar.right <= reader.left + 1
        ];
      })()
    JS

    expect(dimensions[0]).to be > 54
    expect(dimensions[1]).to be(true)
    expect(dimensions[2]).to be(true)
  end

  # Prevents enlarged tab labels from being cropped by the contents toolbar.
  it 'keeps the contents tabs usable with enlarged text' do
    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 1100,
      height: 1200,
      deviceScaleFactor: 1,
      mobile: false
    )
    find('.nm--toolbar [data-toolbar-pinned="contents"]').click
    page.execute_script(<<~JS)
      var toolbar = document.createElement('div');
      toolbar.className = 'cozy-contents-toolbar zoom-test-toolbar';
      toolbar.setAttribute('aria-hidden', 'false');
      toolbar.innerHTML = '<button class="cozy-control button toggled">Table of Contents</button>' +
        '<button class="cozy-control button">Page List</button>';
      toolbar.querySelectorAll('button').forEach(function(button) {
        button.style.fontSize = '200%';
      });
      document.querySelector('.nm--panels').appendChild(toolbar);
    JS

    layout = page.evaluate_script(<<~JS)
      (function() {
        var panel = document.querySelector('.nm--panels').getBoundingClientRect();
        var toolbar = document.querySelector('.nm--panels .zoom-test-toolbar');
        var toolbarRect = toolbar.getBoundingClientRect();
        var buttons = Array.from(toolbar.querySelectorAll('button'));
        var buttonRects = buttons.map(function(button) { return button.getBoundingClientRect(); });
        return [
          getComputedStyle(toolbar).maxHeight,
          getComputedStyle(toolbar).overflow,
          toolbarRect.height,
          toolbarRect.right <= panel.right + 1,
          buttons.every(function(button, index) {
            var rect = buttonRects[index];
            return rect.left >= toolbarRect.left - 1 &&
              rect.right <= toolbarRect.right + 1 &&
              rect.bottom <= toolbarRect.bottom + 1 &&
              button.scrollWidth <= button.clientWidth + 1;
          }),
          buttonRects[1].top >= buttonRects[0].bottom - 1
        ];
      })()
    JS

    expect(layout[0]).to eq('none')
    expect(layout[1]).to eq('visible')
    expect(layout[2]).to be > 100
    expect(layout[3]).to be(true)
    expect(layout[4]).to be(true), layout.inspect
    expect(layout[5]).to be(true), layout.inspect
  end

  # Prevents legacy mobile rules from shrinking new-reader icons at the 800px breakpoint.
  it 'keeps Notes and pagination icons the same size around 800px' do
    visit epub_path(id: file_set.id)
    expect(page).to have_css('.nm--toolbar', wait: 60)
    expect(page).to have_css('#previous > i', wait: 60)

    page.execute_script(<<~JS)
      var control = document.createElement('div');
      control.id = 'notes-breakpoint-test';
      control.className = 'cozy-control';
      control.innerHTML = '<button class="button--sm annotation"><i class="fa fa-pencil"></i></button>';
      document.querySelector('.nm--toolbar').appendChild(control);
    JS

    sizes = [810, 800, 790].map do |width|
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: width,
        height: 1200,
        deviceScaleFactor: 1,
        mobile: false
      )

      page.evaluate_script(<<~JS)
        (function() {
          var notesIcon = document.querySelector('#notes-breakpoint-test i');
          var arrows = Array.from(document.querySelectorAll('#previous > i, #next > i'));
          return [
            getComputedStyle(notesIcon).fontSize,
            arrows.map(function(icon) { return getComputedStyle(icon).fontSize; })
          ];
        })()
      JS
    end

    expect(sizes.drop(1)).to all(eq(sizes.first)), sizes.inspect
  end
end
