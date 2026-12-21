# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Cozy Sun Bear", type: :system, browser: true do
  let(:press) { create(:press, subdomain: 'blue') }
  let(:monograph) { create(:public_monograph, press: press.subdomain, visibility: "open", representative_id: cover.id) }
  let(:cover) { create(:public_file_set, content: File.open(File.join(fixture_path, 'csv', 'miranda.jpg'))) }
  let(:file_set) { create(:public_file_set, id: '999999999', allow_download: 'yes', content: File.open(File.join(fixture_path, 'fake_epub01.epub'))) }
  let!(:fr) { create(:featured_representative, work_id: monograph.id, file_set_id: file_set.id, kind: 'epub') }

  before do
    stub_out_redis
    monograph.ordered_members << cover
    monograph.ordered_members << file_set
    monograph.save!
    cover.save!
    file_set.save!
    UnpackJob.perform_now(file_set.id, 'epub')
  end

  it_behaves_like 'new reader toolbar interactions'

  it "clicking on a chapter link takes you to the correct chapter in CSB" do
    visit monograph_catalog_path(monograph, locale: 'en')
    expect(page).to have_current_path(hyrax_monograph_path(monograph, locale: 'en'))

    # should have an epub download button for the platform_admin
    expect(page).to have_selector('#monograph-download-btn')
    click_button "Download"
    expect(page).to have_content("EPUB (#{ActiveSupport::NumberHelper.number_to_human_size(file_set.file_size.first)})")

    # ensure we're on the right tab to click a ToC link, even though it's the default (I think this also helps timing)
    click_on "Contents"
    expect(page).to have_link "Shields up!"
    # Clicking on chapter 2 in the ToC
    click_on "Shields up!"

    # Takes you to chapter 2 in CSB
    # Don't `sleep` to wait for CSB to load everything, instead have a test that
    # needs something CSB creates. Capybara will handle the rest.
    expect(page).to have_selector('iframe', wait: 60)
    # expect(page).to have_content "some content" doesn't work with CSB, I think it's
    # because of the iframe. This works though:
    expect(page.body.match?(/communal imprints on the universe more possible, as they offer two-player, networked, or online modes/)).to be true
  end

  it 'adapts EPUB preferences below 400px' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 400,
      height: 640,
      deviceScaleFactor: 1,
      mobile: false
    )
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    find('#reader .cozy-preferences').click

    layout_at_400 = page.evaluate_script(<<~JS)
      (function() {
        var modal = document.querySelector('#reader .cozy-modal-preferences');
        var form = modal.querySelector('form');
        var slider = modal.querySelector(
          '.cozy-fieldset-font_options .slider-control input[type="range"], ' +
          '.cozy-fieldset-spacing_options .slider-control input[type="range"]'
        );
        return [
          getComputedStyle(modal.querySelector('#text-preview')).display,
          getComputedStyle(modal.querySelector('#text-preview')).overflowY,
          getComputedStyle(form).overflowY,
          getComputedStyle(slider).display,
          window.innerWidth,
          document.querySelector('#reader').getBoundingClientRect().width,
          modal.getBoundingClientRect().width,
          getComputedStyle(modal).minWidth
        ];
      })()
    JS

    expect(layout_at_400[0]).not_to eq('none')
    expect(layout_at_400[1]).to eq('visible')
    expect(layout_at_400[2]).to eq('auto')
    expect(layout_at_400[3]).not_to eq('none')
    expect(layout_at_400[4]).to eq(400)
    expect(layout_at_400[6]).to be <= layout_at_400[5]
    expect(layout_at_400[7]).to eq('0px')

    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 399,
      height: 640,
      deviceScaleFactor: 1,
      mobile: false
    )
    layout_below_400 = page.evaluate_script(<<~JS)
      (function() {
        var modal = document.querySelector('#reader .cozy-modal-preferences');
        var form = modal.querySelector('form');
        var preview = modal.querySelector('#text-preview');
        var fieldset = modal.querySelector('.cozy-fieldset-font_options');
        var select = fieldset.querySelector('select');
        var radio = modal.querySelector('#text-display-mode input[type="radio"]');
        var slider = modal.querySelector(
          '.cozy-fieldset-font_options .slider-control input[type="range"], ' +
          '.cozy-fieldset-spacing_options .slider-control input[type="range"]'
        );
        var buttons = modal.querySelectorAll('.slider-button');
        var footer = modal.querySelector('.modal__footer');
        var actionButtons = Array.from(footer.querySelectorAll('button'));
        var closeButton = modal.querySelector('.modal__close');
        var previewTop = preview.getBoundingClientRect().top;
        form.scrollTop = 80;
        return [
          getComputedStyle(preview).display,
          getComputedStyle(preview).overflowY,
          getComputedStyle(form).overflowY,
          getComputedStyle(slider).display,
          buttons.length > 0 && Array.from(buttons).every(function(button) { return getComputedStyle(button).display !== 'none'; }),
          getComputedStyle(radio).margin,
          select.getBoundingClientRect().right <= fieldset.getBoundingClientRect().right,
          form.scrollTop,
          preview.getBoundingClientRect().top < previewTop,
          window.innerWidth,
          window.matchMedia('(max-width: 399px)').matches,
          document.querySelector('#reader').getBoundingClientRect().width,
          modal.getBoundingClientRect().width,
          getComputedStyle(modal).minWidth,
          getComputedStyle(footer).display,
          getComputedStyle(footer).flexWrap,
          getComputedStyle(footer).justifyContent,
          getComputedStyle(footer).gap,
          actionButtons.map(function(button) {
            return [getComputedStyle(button).marginLeft, getComputedStyle(button).whiteSpace];
          }),
          getComputedStyle(closeButton, '::before').color
        ];
      })()
    JS

    expect(layout_below_400[0]).not_to eq('none')
    expect(layout_below_400[1]).to eq('visible')
    expect(layout_below_400[2]).to eq('auto')
    expect(layout_below_400[3]).to eq('none')
    expect(layout_below_400[4]).to be(true)
    expect(layout_below_400[5]).to eq('0px')
    expect(layout_below_400[6]).to be(true)
    expect(layout_below_400[7]).to be > 0
    expect(layout_below_400[8]).to be(true)
    expect(layout_below_400[9]).to eq(399)
    expect(layout_below_400[10]).to be(true)
    expect(layout_below_400[12]).to be <= layout_below_400[11]
    expect(layout_below_400[13]).to eq('0px')
    expect(layout_below_400[14..17]).to eq(['flex', 'wrap', 'center', '8px'])
    expect(layout_below_400[18]).to eq([['0px', 'nowrap'], ['0px', 'nowrap']])
    expect(layout_below_400[19]).to eq('rgb(0, 0, 0)')
  end

  it 'reflows the EPUB rendition when the reader viewport changes and permits fullscreen in EPUB frames' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp('Emulation.clearDeviceMetricsOverride')
    page.driver.browser.manage.window.resize_to(1200, 900)
    expect(page).to have_css('#reader .cozy-module-book-epub iframe[allow="fullscreen"][allowfullscreen]', wait: 60)

    widths = page.evaluate_async_script(<<~JS)
      var done = arguments[0];
      var readerShell = document.querySelector('#epub');
      var manager = reader.rendition.manager;
      readerShell.classList.remove('panels-open', 'webgl-panel-open');

      requestAnimationFrame(function() {
        requestAnimationFrame(function() {
          var previousWidth = manager._stageSize.width;
          readerShell.classList.add('panels-open');

          var startedAt = Date.now();
          function waitForReflow() {
            var currentWidth = manager._stageSize.width;
            if (currentWidth !== previousWidth) {
              done([previousWidth, currentWidth]);
            } else if (Date.now() - startedAt > 5000) {
              done([previousWidth, currentWidth, document.querySelector('#reader').clientWidth, readerShell.className]);
            } else {
              requestAnimationFrame(waitForReflow);
            }
          }
          requestAnimationFrame(waitForReflow);
        });
      });
    JS

    expect(widths).not_to be_nil
    expect(widths[1]).to be < widths[0], "EPUB stage size did not follow reader width: #{widths.inspect}"

    guard_result = page.evaluate_script(<<~JS)
      (function() {
        var manager = reader.rendition.manager;
        var resizeGuard = manager.settings.resizeGuard;
        var currentWidth = manager._stageSize.width;
        manager.settings.resizeGuard = function() { return true; };
        manager.resize(currentWidth + 100, manager._stageSize.height);
        var guardedWidth = manager._stageSize.width;
        manager.settings.resizeGuard = resizeGuard;
        return [typeof resizeGuard, currentWidth, guardedWidth];
      })()
    JS

    expect(guard_result[0]).to eq('function')
    expect(guard_result[2]).to eq(guard_result[1])
  end

  it 'preserves the current location when a scroll-mode EPUB is resized' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('#reader .cozy-module-book-epub iframe', wait: 60)
    page.driver.browser.manage.timeouts.script_timeout = 30

    location = page.evaluate_async_script(<<~JS)
      var done = arguments[0];
      var initialLocation = reader.currentLocation();
      if (!initialLocation || !initialLocation.start) {
        done([null, null, null, null, null, null, null, null, 'no-initial-location']);
        return;
      }

      var layoutKey = reader.metadata.layout || 'reflowable';
      reader._cozyOptions[layoutKey] = Object.assign(
        {},
        reader._cozyOptions[layoutKey] || {},
        { flow: 'scrolled-doc' }
      );
      reader.options.flow = 'scrolled-doc';
      reader.reopen(true, initialLocation.start.cfi);

      var startedAt = Date.now();
      var before;
      var previousWidth;

      function poll() {
        try {
          var rendition = reader.rendition;
          var manager = rendition && rendition.manager;
          var currentView = manager && manager.views && manager.current();
          var currentLocation = manager && manager.views && rendition.currentLocation();

          if (
            !before &&
            reader.settings.flow === 'scrolled-doc' &&
            manager &&
            manager.name === 'scrolling' &&
            currentView &&
            currentView.contents &&
            currentLocation &&
            currentLocation.start
          ) {
            before = {
              href: currentLocation.start.href,
              cfi: currentLocation.start.cfi,
              index: currentView.section.index
            };
            previousWidth = manager._stageSize.width;
            manager.resize(previousWidth - 100, manager._stageSize.height);
            setTimeout(poll, 50);
            return;
          }

          if (
            before &&
            manager._stageSize.width !== previousWidth &&
            currentView &&
            currentView.contents &&
            currentLocation &&
            currentLocation.start
          ) {
            done([
              before.href,
              before.cfi,
              currentLocation.start.href,
              currentLocation.start.cfi,
              before.index,
              currentView.section.index,
              previousWidth,
              manager._stageSize.width,
              'resized'
            ]);
          } else if (Date.now() - startedAt > 20000) {
            done([
              before && before.href,
              before && before.cfi,
              currentLocation && currentLocation.start && currentLocation.start.href,
              currentLocation && currentLocation.start && currentLocation.start.cfi,
              before && before.index,
              currentView && currentView.section.index,
              previousWidth,
              manager && manager._stageSize.width,
              before ? 'resize-timeout' : 'scroll-rendition-timeout'
            ]);
          } else {
            setTimeout(poll, 50);
          }
        } catch (error) {
          done([null, null, null, null, null, null, null, null, error.message]);
        }
      }

      poll();
    JS

    expect(location[8]).to eq('resized'), "Scroll-mode resize failed: #{location.inspect}"
    expect(location[2]).to eq(location[0]), "EPUB section changed after resize: #{location.inspect}"
    expect(location[3]).to eq(location[1]), "EPUB CFI changed after resize: #{location.inspect}"
    expect(location[5]).to eq(location[4]), "EPUB view changed after resize: #{location.inspect}"
    expect(location[7]).to be < location[6], "EPUB stage did not resize: #{location.inspect}"
  end

  it 'coalesces EPUB resize redisplays to the latest location' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('#reader .cozy-module-book-epub iframe', wait: 60)

    redisplay_state = page.evaluate_async_script(<<~JS)
      var done = arguments[0];
      var resizeCalls = [];
      var displayCalls = [];
      var originalResize = window.resizeEpubReader;
      var rendition = reader.rendition;
      var originalDisplay = rendition.display;

      if (rendition._resizeDisplayTimeout) {
        clearTimeout(rendition._resizeDisplayTimeout);
      }
      rendition._resizeDisplayTimeout = undefined;
      rendition._resizeDisplayTarget = undefined;
      window.resizeEpubReader = function() {
        resizeCalls.push('resize');
      };
      rendition.display = function(target) {
        displayCalls.push(target);
        return Promise.resolve();
      };

      scheduleEpubReaderResize();
      scheduleEpubReaderResize();
      rendition.onResized({ width: 100, height: 100 }, 'resize-first');
      rendition.onResized({ width: 101, height: 100 }, 'resize-latest');

      setTimeout(function() {
        window.resizeEpubReader = originalResize;
        rendition.display = originalDisplay;
        done([resizeCalls, displayCalls]);
      }, 150);
    JS

    expect(redisplay_state).to eq([['resize'], ['resize-latest']])
  end

  it 'cancels a pending EPUB stage resize callback when its stage is destroyed' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('#reader .cozy-module-book-epub iframe', wait: 60)

    callback_count = page.evaluate_async_script(<<~JS)
      var done = arguments[0];
      var stage = reader.rendition.manager.stage;
      var existingResizeFunc = stage.resizeFunc;

      window.removeEventListener('resize', existingResizeFunc, false);
      existingResizeFunc.cancel();
      stage.resizeFunc = undefined;

      var callbackCount = 0;
      stage.onResize(function() {
        callbackCount += 1;
      });

      var resizeFunc = stage.resizeFunc;
      resizeFunc();
      resizeFunc();
      stage.destroy();

      setTimeout(function() {
        done(callbackCount);
      }, 100);
    JS

    expect(callback_count).to eq(1)
  end

  it 'removes EPUB views from their current parent during cleanup' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    expect(page).to have_css('#reader .cozy-module-book-epub iframe', wait: 60)

    cleanup_state = page.evaluate_async_script(<<~JS)
      var done = arguments[0];
      var views = reader.rendition.manager.views;
      var view = views.first();
      var unexpectedParent = document.createElement('div');
      unexpectedParent.appendChild(view.element);

      views.destroy(view);

      done([view.element.parentNode === null, unexpectedParent.childElementCount]);
    JS

    expect(cleanup_state).to eq([true, 0])
  end

  it 'keeps the contents panel tabs fully visible at narrow widths' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 280,
      height: 640,
      deviceScaleFactor: 1,
      mobile: false
    )
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    find('[data-toolbar-pinned="contents"]').click
    page.execute_script(
      <<~JS
        var toolbar = document.createElement('div');
        toolbar.className = 'cozy-contents-toolbar narrow-test-toolbar';
        toolbar.setAttribute('aria-hidden', 'false');
        toolbar.innerHTML = '<button>Table of Contents</button><button>Page List</button>';
        document.querySelector('.nm--panels').appendChild(toolbar);
      JS
    )

    toolbar_layout = page.evaluate_script(<<~JS)
      (function() {
        var toolbar = document.querySelector('.nm--panels .narrow-test-toolbar');
        var pageListButton = Array.from(toolbar.querySelectorAll('button')).find(function(button) {
          return button.textContent.trim() === 'Page List';
        });
        return [
          getComputedStyle(toolbar).maxHeight,
          getComputedStyle(toolbar).overflow,
          pageListButton.getBoundingClientRect().bottom <= toolbar.getBoundingClientRect().bottom
        ];
      })()
    JS

    expect(toolbar_layout[0]).to eq('none')
    expect(toolbar_layout[1]).to eq('visible')
    expect(toolbar_layout[2]).to be(true)
  end

  it 'exposes EPUB contents navigation as accessible tabs' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    find('[data-toolbar-pinned="contents"]').click

    expect(page).to have_css(
      '.cozy-contents-toolbar[role="tablist"][aria-label="Contents and page navigation"]',
      visible: :all
    )
    expect(page).to have_css('#cozy-contents-contentlist-tab[role="tab"][aria-selected="true"][tabindex="0"][aria-controls="cozy-contents-contentlist-panel"]', visible: :all)
    expect(page).to have_css('#cozy-contents-pagelist-tab[role="tab"][aria-selected="false"][tabindex="-1"][aria-controls="cozy-contents-pagelist-panel"]', visible: :all)
    expect(page).to have_css('#cozy-contents-contentlist-panel[role="tabpanel"][aria-labelledby="cozy-contents-contentlist-tab"]', visible: :all)
    expect(page).to have_css('#cozy-contents-pagelist-panel[role="tabpanel"][aria-labelledby="cozy-contents-pagelist-tab"][hidden]', visible: :all)

    page.execute_script(<<~JS)
      var tablist = document.querySelector('.cozy-contents-toolbar');
      tablist.setAttribute('inert', '');
      tablist.setAttribute('aria-hidden', 'true');
      document.querySelector('#cozy-contents-contentlist-tab').focus();
    JS
    expect(page.evaluate_script('document.activeElement.id')).not_to eq('cozy-contents-contentlist-tab')

    page.execute_script(<<~JS)
      var tablist = document.querySelector('.cozy-contents-toolbar');
      tablist.removeAttribute('inert');
      tablist.setAttribute('aria-hidden', 'false');
      document.querySelector('#cozy-contents-contentlist-tab').focus();
      window.readerArrowReachedDocument = false;
      document.addEventListener('keydown', function(event) {
        if (event.key === 'ArrowRight') {
          window.readerArrowReachedDocument = true;
        }
      }, { once: true });
      document.querySelector('#cozy-contents-contentlist-tab').dispatchEvent(
        new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true })
      );
    JS

    expect(page.evaluate_script('document.activeElement.id')).to eq('cozy-contents-pagelist-tab')
    expect(page.evaluate_script('window.readerArrowReachedDocument')).to be(false)
    expect(page).to have_css('#cozy-contents-contentlist-tab[aria-selected="true"]', visible: :all)
    expect(page).to have_css('#cozy-contents-pagelist-tab[aria-selected="false"][tabindex="0"]', visible: :all)

    find('#cozy-contents-pagelist-tab').send_keys(:space)
    expect(page).to have_css('#cozy-contents-pagelist-tab[aria-selected="true"][tabindex="0"]', visible: :all)
    expect(page).to have_css('#cozy-contents-pagelist-panel[role="tabpanel"][aria-labelledby="cozy-contents-pagelist-tab"]', visible: :all)
    expect(page).not_to have_css('#cozy-contents-pagelist-panel[hidden]', visible: :all)
    expect(page).to have_css('#cozy-contents-contentlist-panel[hidden]', visible: :all)
  end

  it 'stacks the EPUB bottom toolbar and shortens its page placeholder at 760px' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_css('.cozy-control-navigator.initialized', wait: 60)
    page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 760px; flex: 0 0 760px'")
    expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).flexDirection")).to eq('column')
    expect(page).to have_css('#cozy-page-list-pagenum[placeholder="pg #"]', visible: :all)

    page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 761px; flex: 0 0 761px'")
    expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).flexDirection")).to eq('row')
    expect(page).to have_css('#cozy-page-list-pagenum[placeholder="page number"]', visible: :all)

    layout = page.evaluate_script(<<~JS)
      (function() {
        var navigation = document.querySelector('.cozy-control-page-navigation');
        var previousControl = navigation.previousElementSibling;
        var navigationRect = navigation.getBoundingClientRect();
        var previousControlRect = previousControl.getBoundingClientRect();
        var buttons = Array.from(document.querySelectorAll('#previous, #next, button.cozy-preferences'));
        return [
          navigationRect.left - previousControlRect.right,
          buttons.map(function(button) {
            var rect = button.getBoundingClientRect();
            return [rect.width, rect.height];
          })
        ];
      })()
    JS

    expect(layout[0]).to be >= 8
    expect(layout[1]).to all(eq([48, 48])), layout.inspect

    page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 1440px; flex: 0 0 1440px'")
    expect(page.evaluate_script(<<~JS)).to be(true)
      (function() {
        var controls = Array.from(document.querySelectorAll(
          '#reader .cozy-panel-right > .cozy-control'
        )).filter(function(control) {
          var rect = control.getBoundingClientRect();
          return rect.width > 0 && rect.height > 0 && getComputedStyle(control).display !== 'none' &&
            getComputedStyle(control).visibility !== 'hidden';
        });
        var tops = controls.map(function(control) { return control.getBoundingClientRect().top; });
        return Math.max.apply(null, tops) - Math.min.apply(null, tops) < 1;
      })()
    JS
  end

  # Prevents an unavailable page form from reserving space and shifting other controls.
  it 'releases page-list form space when an EPUB has no page-break list' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_css('#reader .cozy-control-navigator.initialized', wait: 60)

    layout = page.evaluate_script(<<~JS)
      (function() {
        var toolbar = document.querySelector('.cozy-module-bottom');
        var control = document.querySelector(
          '#reader .cozy-panel-right > .cozy-control:has(form.cozy-page-list-form)'
        );
        var navigator = document.querySelector('#reader .cozy-control-navigator');
        var originalToolbarStyle = toolbar.style.cssText;
        var originalDisplay = control.style.display;
        var originalPageListUnavailable = control.classList.contains('cozy-page-list-unavailable');
        var originalAriaHidden = control.getAttribute('aria-hidden');

        var results = [761, 1440].map(function(width) {
          toolbar.style.cssText = 'width: ' + width + 'px; flex: 0 0 ' + width + 'px';
          var collapsed = [
            control.classList.contains('cozy-page-list-unavailable'),
            getComputedStyle(control).display,
            getComputedStyle(control).visibility,
            control.getBoundingClientRect().width,
            navigator.getBoundingClientRect().width
          ];

          control.classList.remove('cozy-page-list-unavailable');
          control.style.display = '';
          control.setAttribute('aria-hidden', 'false');
          var expanded = [
            control.getBoundingClientRect().width,
            navigator.getBoundingClientRect().width,
            parseFloat(getComputedStyle(control.parentElement).columnGap)
          ];

          control.classList.toggle('cozy-page-list-unavailable', originalPageListUnavailable);
          control.style.display = originalDisplay;
          if (originalAriaHidden === null) {
            control.removeAttribute('aria-hidden');
          } else {
            control.setAttribute('aria-hidden', originalAriaHidden);
          }
          return [collapsed, expanded];
        });

        toolbar.style.cssText = originalToolbarStyle;
        return results;
      })()
    JS

    layout.each do |collapsed, expanded|
      expect(collapsed[0]).to be(true)
      expect(collapsed[1..2]).to eq(['none', 'hidden'])
      expect(collapsed[3]).to eq(0)
      expect(collapsed[4] - expanded[1]).to eq(expanded[0] + expanded[2])
    end
  end

  # Prevents EPUBs without page breaks from exposing a dead form or stale loading status.
  it 'keeps the page-list form hidden for EPUBs without page-break lists' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_css('#reader .cozy-control-navigator.initialized', wait: 60)

    page_list_state = page.evaluate_script(<<~JS)
      (function() {
        var control = document.querySelector(
          '#reader .cozy-panel-right > .cozy-control:has(form.cozy-page-list-form)'
        );
        return [
          control.getAttribute('aria-hidden'),
          control.getAttribute('role'),
          control.getAttribute('aria-label'),
          control.querySelector('form').hasAttribute('role'),
          getComputedStyle(control).visibility,
          control.getAttribute('aria-busy'),
          control.querySelector('input').disabled,
          control.querySelector('button').disabled,
          control.parentElement.querySelector('.cozy-page-list-loading').textContent.trim()
        ];
      })()
    JS

    expect(page_list_state).to eq(
      ['true', 'navigation', 'Go to page number', false, 'hidden', 'false', true, true, '']
    )
  end

  it 'keeps EPUB scroll flow vertical-only and within the viewport at mobile widths' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_selector('#reader .cozy-module-book-epub iframe', wait: 60)
    expect(page).to have_css('#reader .cozy-control-navigator.initialized', wait: 60)
    navigator_state = page.evaluate_script(<<~JS)
      (function() {
        var navigator = document.querySelector('#reader .cozy-control-navigator');
        return [
          getComputedStyle(navigator).opacity,
          navigator.querySelector('input[type="range"]').disabled,
          navigator.getAttribute('aria-busy'),
          navigator.querySelector('.cozy-navigator-loading').hidden,
          navigator.querySelector('.cozy-navigator-location-status').hidden
        ];
      })()
    JS
    expect(navigator_state).to eq(['1', false, 'false', true, false])
    loading_state = page.evaluate_script(<<~JS)
      (function() {
        var navigator = document.querySelector('#reader .cozy-control-navigator');
        var slider = navigator.querySelector('input[type="range"]');
        var loading = navigator.querySelector('.cozy-navigator-loading');
        var location = navigator.querySelector('.cozy-navigator-location-status');
        navigator.setAttribute('aria-busy', 'true');
        slider.disabled = true;
        loading.hidden = false;
        location.hidden = true;
        var state = [
          getComputedStyle(navigator).opacity,
          loading.textContent.trim(),
          loading.hidden,
          getComputedStyle(location).display,
          slider.disabled
        ];
        navigator.setAttribute('aria-busy', 'false');
        slider.disabled = false;
        loading.hidden = true;
        location.hidden = false;
        return state;
      })()
    JS
    expect(loading_state).to eq(['0.55', 'Loading locations...', false, 'none', true])

    [953, 952].each do |width|
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: width,
        height: 844,
        deviceScaleFactor: 1,
        mobile: false
      )
      stage_overflow = page.evaluate_script(<<~JS)
        (function() {
          var container = document.querySelector('#reader .epub-container');
          return [getComputedStyle(container).overflowX, getComputedStyle(container).overflowY];
        })()
      JS
      expect(stage_overflow).to eq(['hidden', 'auto'])

      layout = page.evaluate_script(<<~JS)
        (function() {
          document.body.style.width = 'calc(100% - 16px)';
          var body = document.body.getBoundingClientRect();
          var reader = document.querySelector('#epub').getBoundingClientRect();
          return [
            reader.right - body.right,
            document.documentElement.scrollWidth - document.documentElement.clientWidth
          ];
        })()
      JS
      expect(layout[0]).to be <= 1, "reader exceeds body width at #{width}px: #{layout.inspect}"
      expect(layout[1]).to be <= 1, "document scrolls horizontally at #{width}px: #{layout.inspect}"
    end

    height_layout = page.evaluate_script(<<~JS)
      (function() {
        var shell = document.querySelector('#epub');
        var reader = document.querySelector('#reader');
        shell.style.height = '700px';
        var heights = [shell, reader].map(function(element) {
          return element.getBoundingClientRect().height;
        });
        shell.style.height = '';
        return heights;
      })()
    JS
    expect(height_layout[1]).to be <= height_layout[0] + 1
  end

  # Prevents responsive wrapping from breaking the normal compact, single-row layout.
  it 'stacks the EPUB navigator above a single row of controls at 320px' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_css('.cozy-control-navigator.initialized', wait: 60)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 320,
      height: 844,
      deviceScaleFactor: 1,
      mobile: false
    )

    layout = page.evaluate_script(<<~JS)
      (function() {
        var navigator = document.querySelector('#reader .cozy-control-navigator');
        var row = document.querySelector('#reader .cozy-panel-right');
        var controls = Array.from(row.children).filter(function(control) {
          var rect = control.getBoundingClientRect();
          return !control.classList.contains('u-screenreader') && rect.width > 0 && rect.height > 0 &&
            getComputedStyle(control).display !== 'none' && getComputedStyle(control).visibility !== 'hidden';
        });
        var tops = controls.map(function(control) { return control.getBoundingClientRect().top; });
        var unavailablePageList = row.querySelector('.cozy-page-list-unavailable');
        var rowRect = row.getBoundingClientRect();
        var navigatorRect = navigator.getBoundingClientRect();
        return [
          getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).flexDirection,
          navigatorRect.bottom <= rowRect.top,
          getComputedStyle(row).flexWrap,
          Math.max.apply(null, tops) - Math.min.apply(null, tops),
          rowRect.right <= document.documentElement.clientWidth + 1,
          document.querySelectorAll('.cozy-pagination-controls, .cozy-preferences-controls').length,
          unavailablePageList && unavailablePageList.getAttribute('aria-hidden') === 'true' &&
            getComputedStyle(unavailablePageList).display === 'none'
        ];
      })()
    JS

    expect(layout[0..2]).to eq(['column', true, 'wrap'])
    expect(layout[3]).to be <= 2
    expect(layout[4..6]).to eq([true, 0, true])

    if page.has_css?('.nm--toolbar .cozy-citation')
      expect(page).to have_css('.nm--toolbar .cozy-citation[aria-label="Cite this Book"]')
      expect(page.evaluate_script(<<~JS)).to be(true)
        (function() {
          var info = document.querySelector('#action-info');
          var citation = document.querySelector('.nm--toolbar .cozy-citation').closest('.cozy-control');
          var citationIcon = citation.querySelector('svg.bi-chat-right-quote');
          var infoIcon = info.querySelector('i');
          return info.nextElementSibling === citation &&
            !!citationIcon &&
            getComputedStyle(citationIcon).fill === getComputedStyle(infoIcon).color;
        })()
      JS
    end
  end

  it 'expands EPUB information and TTS dialogs to the reader width on mobile' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 390,
      height: 844,
      deviceScaleFactor: 1,
      mobile: false
    )

    expect(page).to have_css('.nm--reader .cozy-modal:has(.cozy-bib-info-value)', visible: :all)
    find('#action-info').click
    expect(page).to have_css('.nm--reader .cozy-modal[aria-hidden="false"]:has(.cozy-bib-info-value)')
    expect(page).to have_css('.nm--reader .cozy-modal[aria-hidden="false"]:has(.cozy-bib-info-value) main[tabindex="0"]')
    find('.nm--reader .cozy-modal[aria-hidden="false"] .modal__close').native.send_keys(:tab)
    expect(page).to have_css('.nm--reader .cozy-modal[aria-hidden="false"]:has(.cozy-bib-info-value) main:focus')
    info_widths = page.evaluate_script(<<~JS)
      (function() {
        var modal = document.querySelector('.nm--reader .cozy-modal[aria-hidden="false"]');
        return [
          document.querySelector('#reader').getBoundingClientRect().width,
          modal.querySelector('.modal__container').getBoundingClientRect().width
        ];
      })()
    JS
    expect((info_widths[0] - info_widths[1]).abs).to be < 1

    find('.nm--reader .cozy-modal[aria-hidden="false"] .modal__close').click
    find('#action-tts-help').click
    expect(page).to have_css('.nm--reader .cozy-modal[aria-hidden="false"]:has(#text-to-speech-help-info)')
    tts_widths = page.evaluate_script(<<~JS)
      [
        document.querySelector('#reader').getBoundingClientRect().width,
        document.querySelector('.nm--reader .cozy-modal[aria-hidden="false"] .modal__container').getBoundingClientRect().width
      ]
    JS
    expect((tts_widths[0] - tts_widths[1]).abs).to be < 1
  end

  it 'keeps EPUB primary tools visible and closes the More menu after a selection' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 390,
      height: 320,
      deviceScaleFactor: 1,
      mobile: false
    )

    expect(page).to have_css('#action-more', visible: true)
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="contents"]', visible: :all)
    expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="search"]', visible: :all)
    find('#action-more').click
    expect(page).to have_css('#reader-toolbar-more-menu', visible: true)
    expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader-toolbar-more-menu')).display")).to eq('grid')

    page.execute_script(<<~JS)
      var annotationPanel = document.createElement('div');
      annotationPanel.id = 'test-annotation-panel';
      annotationPanel.setAttribute('aria-hidden', 'true');
      document.querySelector('.nm--panels').appendChild(annotationPanel);
      annotationPanel.setAttribute('aria-hidden', 'false');
    JS
    expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)
    page.execute_script("document.querySelector('#test-annotation-panel').setAttribute('aria-hidden', 'true')")

    find('#action-more').click
    expect(page).to have_css('#reader-toolbar-more-menu', visible: true)
    find('#reader-toolbar-more-menu .cozy-control > button', match: :first).click
    expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)
  end

  it 'opens EPUB social sharing links in a full-width modal on mobile' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 390,
      height: 844,
      deviceScaleFactor: 1,
      mobile: false
    )

    find('.nm--toolbar .cozy-social-share').click
    expect(page).to have_css('#reader .cozy-modal-social-share', visible: true)
    expect(page).to have_css('.cozy-social-share-links a', count: 4)
    link_default_prevented = page.evaluate_script(<<~JS)
      (function() {
        var link = document.querySelector('.cozy-social-share-links a');
        var defaultPrevented;
        link.addEventListener('click', function(event) {
          defaultPrevented = event.defaultPrevented;
          event.preventDefault();
        }, { once: true });
        link.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
        return defaultPrevented;
      })()
    JS
    expect(link_default_prevented).to be(false)
    modal_widths = page.evaluate_script(<<~JS)
      [
        document.querySelector('#reader').getBoundingClientRect().width,
        document.querySelector('#reader .cozy-modal-social-share').getBoundingClientRect().width
      ]
    JS
    expect((modal_widths[0] - modal_widths[1]).abs).to be < 1
  end

  it 'keeps EPUB social sharing links compact on wider screens' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.manage.window.resize_to(1440, 900)

    find('.nm--toolbar .cozy-social-share').click
    modal_width = page.evaluate_script("document.querySelector('#reader .cozy-modal-social-share').getBoundingClientRect().width")

    expect(modal_width).to be <= 400
  end

  it 'keeps EPUB mobile search results available in the compact navigator' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    click_button 'Accept Cookies' if page.has_button?('Accept Cookies')
    page.driver.browser.execute_cdp(
      'Emulation.setDeviceMetricsOverride',
      width: 390,
      height: 844,
      deviceScaleFactor: 1,
      mobile: false
    )
    expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader')).gridColumnStart")).to eq('3')
    expect(page.evaluate_script("document.querySelector('#reader').getBoundingClientRect().width")).to be > 0
    status_font_sizes = page.evaluate_script("Array.from(document.querySelectorAll('.cozy-navigator-range__status')).map(function(status) { return getComputedStyle(status).fontSize })")
    expect(status_font_sizes).not_to be_empty
    expect(status_font_sizes).to all(eq('12px'))

    find('[data-toolbar-pinned="search"]').click
    fill_in 'Search in this text', with: 'communal'
    find('.cozy-search button[type="submit"]').click
    expect(page).to have_css('a.search-result', text: /communal/i)
    expect(page).not_to have_css('.cozy-modal-search a.search-result > i', text: /•/)
    expect(page.evaluate_script("getComputedStyle(document.querySelector('.cozy-modal-search a.search-result > i')).fontWeight")).to eq('700')
    expect(page.evaluate_script("getComputedStyle(document.querySelector('.cozy-modal-search a.search-result')).flexDirection")).to eq('column')

    result_count = all('.cozy-modal-search a.search-result').length
    find('.cozy-modal-search a.search-result', match: :first).click
    expect(page).to have_css('.search-results-navigator:not([hidden])')
    expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result 1 of #{result_count}")
    expect(page).to have_css('.search-results-actions .search-results-open', text: 'Open all Search results')
    expect(page.evaluate_script("getComputedStyle(document.querySelector('.search-results-open')).textDecorationLine")).to eq('underline')
    expect(page).not_to have_css('.cozy-modal-search', visible: true)
    expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).display")).to eq('none')

    if result_count > 1
      expect(page).to have_css('.search-results-stepper .search-results-separator', count: 2)
      find('.search-results-open').native.send_keys(:tab)
      expect(page).to have_css('.search-results-close:focus')
      find('.search-results-close').native.send_keys(:tab)
      expect(page).to have_css('.search-results-previous:focus')
      find('.search-results-previous').native.send_keys(:enter)
      expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result #{result_count} of #{result_count}")
      expect(page).to have_css('.search-results-previous:focus')
      find('.search-results-previous').native.send_keys(:tab)
      expect(page).to have_css('.search-results-next:focus')
      find('.search-results-next').native.send_keys(:enter)
      expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result 1 of #{result_count}")
      expect(page).to have_css('.search-results-next:focus')
    else
      expect(page).not_to have_css('.search-results-previous')
      expect(page).not_to have_css('.search-results-next')
    end

    if result_count > 1
      find('.search-results-next').native.send_keys(:shift, :tab)
      expect(page).to have_css('.search-results-previous:focus')
      find('.search-results-previous').native.send_keys(:shift, :tab)
      expect(page).to have_css('.search-results-close:focus')
      find('.search-results-close').native.send_keys(:shift, :tab)
      expect(page).to have_css('.search-results-open:focus')
      find('.search-results-open').native.send_keys(:enter)
    else
      find('.search-results-open').click
    end
    expect(page).to have_field('Search in this text', with: 'communal')
    expect(page).to have_css('.cozy-modal-search a[aria-current="true"]')
    find('[data-toolbar-pinned="search"]').click
    expect(page).to have_css('.search-results-navigator:not([hidden])')

    find('.nm--toolbar .cozy-social-share').click
    expect(page).to have_css('#reader .cozy-modal-social-share', visible: true)
    expect(page).not_to have_css('.search-results-navigator:not([hidden])')
    find('#reader .cozy-modal-social-share .modal__close').click
    expect(page).not_to have_css('.search-results-navigator:not([hidden])')

    find('[data-toolbar-pinned="search"]').click
    expect(page).to have_css('.cozy-modal-search', visible: true)
    find('.cozy-modal-search .modal__close').native.send_keys(:shift, :tab)
    expect(page).to have_css('.cozy-modal-search a.search-result:focus')
    all('.cozy-modal-search a.search-result').last.native.send_keys(:tab)
    expect(page).to have_css('.cozy-modal-search .modal__close:focus')
    find('.cozy-modal-search a[aria-current="true"]').click
    expect(page).to have_css('.search-results-navigator:not([hidden])')

    page.execute_script(<<~JS)
      var annotationPanel = document.createElement('div');
      annotationPanel.id = 'test-annotation-panel';
      annotationPanel.setAttribute('aria-hidden', 'true');
      document.querySelector('.nm--panels').appendChild(annotationPanel);
      annotationPanel.setAttribute('aria-hidden', 'false');
    JS
    expect(page).not_to have_css('.search-results-navigator:not([hidden])')
    page.execute_script("document.querySelector('#test-annotation-panel').setAttribute('aria-hidden', 'true')")
    expect(page).not_to have_css('.search-results-navigator:not([hidden])')

    find('[data-toolbar-pinned="search"]').click
    expect(page).to have_css('.cozy-modal-search', visible: true)
    find('.cozy-modal-search a[aria-current="true"]').click
    expect(page).to have_css('.search-results-navigator:not([hidden])')

    find('.search-results-open').native.send_keys(:tab)
    expect(page).to have_css('.search-results-close:focus')
    find('.search-results-close').native.send_keys(:enter)
    expect(page).not_to have_css('.search-results-navigator:not([hidden])')
    expect(page).to have_css('[data-toolbar-pinned="search"]:focus')
  end

  it 'waits for a valid location before enabling the navigator without reloading' do
    allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true)

    visit epub_path(id: file_set.id)
    expect(page).to have_selector('#reader .cozy-control-navigator.initialized', wait: 60)

    navigator_states = page.evaluate_script(<<~JS)
      (function() {
        sessionStorage.removeItem('navigator_location_reload_test');
        window.__navigatorLocationReloadTest = true;
        window.addEventListener('beforeunload', function() {
          sessionStorage.setItem('navigator_location_reload_test', 'reloaded');
        }, { once: true });
        var readerInstance = navigatorControl._reader;
        var currentLocation = readerInstance.currentLocation;
        readerInstance.currentLocation = function() { return {}; };
        navigatorControl._initiated = false;
        navigatorControl._control.disabled = true;
        navigatorControl._loadingStatus.hidden = false;
        navigatorControl._locationStatus.hidden = true;
        navigatorControl._container.setAttribute('aria-busy', 'true');
        navigatorControl._initializeNavigator(reader.locations);
        var disabledWhileLocationMissing = navigatorControl._control.disabled;
        readerInstance.currentLocation = currentLocation;
        readerInstance.fire('relocated', readerInstance.currentLocation());
        return [
          disabledWhileLocationMissing,
          navigatorControl._control.disabled,
          navigatorControl._loadingStatus.hidden,
          navigatorControl._locationStatus.hidden,
          navigatorControl._container.getAttribute('aria-busy')
        ];
      })()
    JS

    expect(page.evaluate_script('window.__navigatorLocationReloadTest')).to be(true)
    expect(page.evaluate_script("sessionStorage.getItem('navigator_location_reload_test')")).to be_nil
    expect(navigator_states).to eq([true, false, true, false, 'false'])
  end
end
