# frozen_string_literal: true

require 'rails_helper'

# System spec for the iframe-based PDF ebook reader (pdf.js 6.5.438).
# Checks that:
#   - The cozy-sun-bear chrome renders on the parent page
#   - The stock pdf.js toolbar is NOT visible (hidden by cozy-iframe-overrides.css inside the iframe)
#   - Both reader styles pass a cache-busted PDF file URL to the viewer iframe
#   - Basic page navigation controls are available
#   - The vendored module loads and renders a PDF page in both reader layouts
#
# NOTE: Full headless rendering (PDF pages painted inside the iframe) is impractical in CI
# because the browser cannot serve range-requests to itself in the test environment.
# These specs assert the parent-side cozy chrome and iframe presence; deep pdf.js internals
# (actual page rendering, search results) require manual functional testing.

RSpec.describe "PDF Ebook Reader", type: :system, browser: true do
  let(:press) { create(:press) }
  let(:monograph) { create(:public_monograph, press: press.subdomain, representative_id: cover.id) }
  let(:cover) { create(:file_set, content: File.open(File.join(fixture_path, 'csv', 'miranda.jpg'))) }
  let(:file_set) do
    create(:public_file_set,
           id: '999999990',
           allow_download: 'no',
           content: File.open(File.join(fixture_path, 'lorum_ipsum_toc.pdf')))
  end
  let(:fr) { create(:featured_representative, work_id: monograph.id, file_set_id: file_set.id, kind: 'pdf_ebook') }

  before do
    stub_out_redis
    monograph.ordered_members << cover
    monograph.ordered_members << file_set
    monograph.save!
    cover.save!
    file_set.save!
    UnpackJob.perform_now(file_set.id, 'pdf_ebook')
    fr
  end

  # Comment this method out to see screenshots on failures in tmp/screenshots
  def take_failed_screenshot
    false
  end

  shared_examples 'public OA monograph with pdf_ebook' do
    it 'renders the cozy-sun-bear reader chrome on the parent page' do
      visit epub_path(id: file_set.id)

      # The cozy-sun-bear reader container should be present on the parent page
      expect(page).to have_css('#reader')
      expect(page).to have_css('#epub')
    end

    [true, false].each do |use_new_reader|
      it "embeds the pdf.js viewer with a cache-busted file URL in the #{use_new_reader ? 'new' : 'old'} reader" do
        allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(use_new_reader)
        allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:browser_cache_breaker).and_return('1700000000')

        visit epub_path(id: file_set.id)

        iframe = find('iframe#pdf-viewer-iframe', visible: :all)
        viewer_url = URI.parse(iframe[:src])
        expect(viewer_url.path).to eq('/pdfjs-6.5.438/web/viewer.html')

        viewer_params = URI.decode_www_form(viewer_url.query).to_h
        expected_file_url = URI.join(page.current_url, "/epubs/#{file_set.id}/file?1700000000").to_s
        expect(viewer_params.fetch('file')).to eq(expected_file_url)
      end
    end

    it 'loads the vendored PDF module and hides its stock chrome inside the iframe' do
      visit epub_path(id: file_set.id)

      within_frame('pdf-viewer-iframe') do
        expect(page).to have_css('#viewer .page canvas', wait: 30)
        expect(page.evaluate_script('window.pdfjsLib.version')).to eq('6.5.438')
        expect(page).to have_css('link[href="cozy-iframe-overrides.css"]', visible: :all)
        expect(page).to have_css('#outerContainer .toolbar', visible: :hidden)
        expect(page).to have_css('#viewsManager', visible: :hidden)
      end
    end

    it 'finds PDF text through the parent search controls' do
      visit epub_path(id: file_set.id)

      expect(page).to have_css('#cozy-search-string', visible: :all)
      find('button[aria-label="Search"]', match: :first).click
      fill_in 'Search in this text', with: 'ipsum'
      find('.cozy-search button[type="submit"]').click

      expect(page).to have_css('a.search-result', text: /ipsum/i)
    end

    it 'copies the outline and renders clickable page thumbnails' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 375,
        height: 640,
        deviceScaleFactor: 1,
        mobile: false
      )

      expect(page).to have_css('#cozy-search-string', visible: :all)
      within_frame('pdf-viewer-iframe') do
        expect(page).to have_css('#outlinesView a', visible: :all)
      end
      find('#sidebarToggle').click
      expect(page).to have_css('#outlineView a')
      sidebar_tabs = page.evaluate_script(<<~JS)
        (function() {
          var tabs = document.querySelector('#toolbarSidebar .splitToolbarButton');
          return [
            getComputedStyle(tabs).flexDirection,
            tabs.querySelector('#viewOutline').getBoundingClientRect().top,
            tabs.querySelector('#viewThumbnail').getBoundingClientRect().top
          ];
        })()
      JS
      expect(sidebar_tabs[0]).to eq('column')
      expect(sidebar_tabs[1]).to be < sidebar_tabs[2]

      click_button 'Page List'
      expect(page).to have_css('#thumbnailView .thumbnail[page-number="2"] img[src^="data:image/jpeg"]')
      find('#thumbnailView .thumbnail[page-number="2"]').click

      within_frame('pdf-viewer-iframe') do
        expect(page.evaluate_script('window.PDFViewerApplication.page')).to eq(2)
      end
    end

    it 'does not render the stock pdf.js toolbar in the parent page' do
      visit epub_path(id: file_set.id)

      # The stock pdf.js toolbar lives inside the iframe (and is hidden by cozy-iframe-overrides.css).
      # It must NOT appear as a direct child of the parent document.
      expect(page).not_to have_css('#toolbarContainer', visible: :visible)
      expect(page).not_to have_css('#toolbarViewer', visible: :visible)
    end

    it 'has the aria live region for loading progress on the parent page' do
      visit epub_path(id: file_set.id)

      expect(page).to have_css('#pdfLoadingProgressBar[role="status"][aria-live="polite"]')
    end
  end

  context 'with the new reader layout' do
    before { allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(true) }

    it_behaves_like 'public OA monograph with pdf_ebook'

    it 'exposes PDF contents navigation as accessible tabs' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 375,
        height: 640,
        deviceScaleFactor: 1,
        mobile: false
      )

      expect(page).to have_css('#cozy-search-string', visible: :all)
      within_frame('pdf-viewer-iframe') do
        expect(page).to have_css('#outlinesView a', visible: :all)
      end
      find('#sidebarToggle').click

      expect(page).to have_css('#toolbarSidebar .splitToolbarButton[role="tablist"][aria-label="Contents views"][aria-orientation="vertical"]')
      expect(page).to have_css('#viewOutline[role="tab"][aria-selected="true"][tabindex="0"][aria-controls="outlineView"]', visible: :all)
      expect(page).to have_css('#viewThumbnail[role="tab"][aria-selected="false"][tabindex="-1"][aria-controls="thumbnailView"]', visible: :all)
      expect(page).to have_css('#outlineView[role="tabpanel"][aria-labelledby="viewOutline"]', visible: :all)
      expect(page).to have_css('#thumbnailView[role="tabpanel"][aria-labelledby="viewThumbnail"][hidden]', visible: :all)
      expect(page).not_to have_css('#viewAttachments[role="tab"]', visible: :all)

      page.execute_script(<<~JS)
        document.querySelector('#viewOutline').focus();
        document.querySelector('#viewOutline').dispatchEvent(
          new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true })
        );
      JS
      expect(page.evaluate_script('document.activeElement.id')).to eq('viewThumbnail')
      expect(page).to have_css('#viewOutline[aria-selected="true"]', visible: :all)
      expect(page).to have_css('#viewThumbnail[aria-selected="false"][tabindex="0"]', visible: :all)

      find('#viewThumbnail').send_keys(:space)
      expect(page).to have_css('#viewThumbnail[aria-selected="true"][tabindex="0"]', visible: :all)
      expect(page).to have_css('#viewOutline[aria-selected="false"][tabindex="-1"]', visible: :all)
      expect(page).to have_css('#thumbnailView[role="tabpanel"][aria-labelledby="viewThumbnail"]', visible: :all)
      expect(page).to have_css('#outlineView[hidden]', visible: :all)
    end

    it 'keeps modal close controls black on narrow screens' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 399,
        height: 640,
        deviceScaleFactor: 1,
        mobile: false
      )
      find('#reader .cozy-preferences').click

      close_color = page.evaluate_script(<<~JS)
        (function() {
          var close = document.querySelector('#reader .cozy-modal-preferences .modal__close');
          return [
            getComputedStyle(close).color,
            getComputedStyle(close, '::before').color
          ];
        })()
      JS
      expect(close_color).to eq(['rgb(0, 0, 0)', 'rgb(0, 0, 0)'])
    end

    it 'places the bottom navigation and settings controls in labeled landmarks' do
      visit epub_path(id: file_set.id)

      expect(page).to have_css('.cozy-control-navigator.initialized', wait: 60)
      navigator_state = page.evaluate_script(<<~JS)
        (function() {
          var navigator = document.querySelector('#reader .cozy-control-navigator');
          return [
            navigator.querySelector('input[type="range"]').disabled,
            navigator.getAttribute('aria-busy')
          ];
        })()
      JS
      expect(navigator_state).to eq([false, 'false'])

      expect(page).to have_css(
        '.cozy-control-navigator[role="navigation"][aria-label="Navigation slider and current location information"]',
        visible: :all
      )
      expect(page).to have_css(
        'form.cozy-page-list-form[role="navigation"][aria-label="Go to page number"]',
        visible: :all
      )
      expect(page).to have_css('.cozy-pagination-controls > .cozy-control-page-navigation', visible: :all)
      expect(page).to have_css(
        'div[role="navigation"][aria-label="Page forward and backward"] > .cozy-control-previous',
        visible: :all
      )
      expect(page).to have_css(
        'div[role="navigation"][aria-label="Page forward and backward"] > .cozy-control-next',
        visible: :all
      )
      expect(page).to have_css(
        '.cozy-preferences-controls > .cozy-control[role="region"][aria-label="Text settings"] .cozy-preferences',
        visible: :all
      )
      expect(page).to have_css(
        '#reader[role="region"][aria-label="PDF reader"] #pdfLoadingProgressBar[role="status"][aria-live="polite"]',
        visible: :all
      )

      if page.has_css?('.cozy-citation')
        expect(page).to have_css(
          '.cozy-preferences-controls > .cozy-control[role="region"][aria-label="Citation tool"] .cozy-citation',
          visible: :all
        )
      end
    end

    it 'stacks the bottom toolbar and shortens the page placeholder at 760px' do
      visit epub_path(id: file_set.id)

      page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 760px; flex: 0 0 760px'")
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).flexDirection")).to eq('column')
      expect(page).to have_css('#cozy-page-list-pagenum[placeholder="pg #"]', visible: :all)

      page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 761px; flex: 0 0 761px'")
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).flexDirection")).to eq('row')
      expect(page).to have_css('#cozy-page-list-pagenum[placeholder="page number"]', visible: :all)
    end

    it 'keeps PDF Cite last and centered at narrow widths' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 320,
        height: 844,
        deviceScaleFactor: 1,
        mobile: false
      )
      page.execute_script(<<~JS)
        var row = document.querySelector('#reader .cozy-panel-navigator > .cozy-panel-right');
        if (!row.querySelector('button.cozy-citation')) {
          var control = document.createElement('div');
          control.className = 'cozy-control';
          control.innerHTML = '<button class="button--sm cozy-citation">Cite</button>';
          row.querySelector('.cozy-preferences-controls').appendChild(control);
        }
      JS

      layout = page.evaluate_script(<<~JS)
        (function() {
          var row = document.querySelector('#reader .cozy-panel-navigator > .cozy-panel-right');
          var rotate = document.querySelector('#pageRotateCw');
          var preferences = document.querySelector('#reader button.cozy-preferences');
          var citation = document.querySelector('#reader button.cozy-citation');
          var citationRect = citation.getBoundingClientRect();
          var range = document.createRange();
          range.selectNodeContents(citation);
          var textRect = range.getBoundingClientRect();
          return [
            getComputedStyle(rotate).marginLeft,
            getComputedStyle(rotate).marginRight,
            range.getClientRects().length,
            Math.abs((textRect.left + textRect.width / 2) - (citationRect.left + citationRect.width / 2)),
            Math.abs((textRect.top + textRect.height / 2) - (citationRect.top + citationRect.height / 2)),
            Boolean(preferences.compareDocumentPosition(citation) & Node.DOCUMENT_POSITION_FOLLOWING),
            getComputedStyle(row).alignItems,
            Array.from(row.children).map(function(control) { return getComputedStyle(control).alignItems }),
            Array.from(row.querySelectorAll('.cozy-pagination-controls button, .cozy-pagination-controls a, .cozy-preferences-controls button, .cozy-preferences-controls a')).map(function(button) {
              return getComputedStyle(button).alignItems;
            })
          ];
        })()
      JS

      expect(layout[0]).to eq('0px'), layout.inspect
      expect(layout[1]).to eq('0px')
      expect(layout[2]).to eq(1)
      expect(layout[3]).to be < 1
      expect(layout[4]).to be < 1
      expect(layout[5]).to be(true)
      expect(layout[6]).to eq('center')
      expect(layout[7]).to all(eq('center'))
      expect(layout[8]).to all(eq('center'))

      icon_sizes = page.evaluate_script(<<~JS)
        ['#pageRotateCw > i', '#previous > i', '#next > i'].map(function(selector) {
          return getComputedStyle(document.querySelector(selector)).fontSize;
        })
      JS
      expect(icon_sizes.uniq.length).to eq(1)
    end

    it 'centers PDF pagination arrows within their buttons above the mobile breakpoint' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 1200,
        height: 844,
        deviceScaleFactor: 1,
        mobile: false
      )
      page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 761px; flex: 0 0 761px'")

      arrow_layout = page.evaluate_script(<<~JS)
        ['#previous', '#next'].map(function(selector) {
          var button = document.querySelector(selector);
          var icon = button.querySelector('i');
          var buttonRect = button.getBoundingClientRect();
          var controlRect = button.parentElement.getBoundingClientRect();
          var iconRect = icon.getBoundingClientRect();
          return [
            getComputedStyle(button).display,
            getComputedStyle(button).alignItems,
            Math.abs((iconRect.top + iconRect.height / 2) - (buttonRect.top + buttonRect.height / 2)),
            Math.abs((iconRect.top + iconRect.height / 2) - (controlRect.top + controlRect.height / 2)),
            getComputedStyle(button).textDecorationLine
          ];
        })
      JS
      arrow_row = page.evaluate_script(<<~JS)
        (function() {
          var navigation = document.querySelector('.cozy-control-page-navigation');
          var previous = document.querySelector('#previous').getBoundingClientRect();
          var next = document.querySelector('#next').getBoundingClientRect();
          var navigationRect = navigation.getBoundingClientRect();
          var previousControlRect = navigation.previousElementSibling.getBoundingClientRect();
          var buttons = Array.from(document.querySelectorAll('#pageRotateCw, #previous, #next, button.cozy-preferences'));
          var paginationIcons = Array.from(document.querySelectorAll('#pageRotateCw > i, #previous > i, #next > i'));
          return [
            getComputedStyle(navigation).display,
            Math.abs(previous.top - next.top),
            navigationRect.left - previousControlRect.right,
            buttons.map(function(button) {
              var rect = button.getBoundingClientRect();
              return [rect.width, rect.height];
            }),
            paginationIcons.map(function(icon) { return getComputedStyle(icon).fontSize }),
            getComputedStyle(document.querySelector('#pageRotateCw')).backgroundColor
          ];
        })()
      JS

      expect(arrow_layout.map(&:first)).to all(eq('flex'))
      expect(arrow_layout.map { |layout| layout[1] }).to all(eq('center'))
      expect(arrow_layout.map { |layout| layout[2] }).to all(be < 1)
      expect(arrow_layout.map { |layout| layout[3] }).to all(be < 1)
      expect(arrow_layout.map { |layout| layout[4] }).to all(eq('none'))
      expect(arrow_row[0]).to eq('flex')
      expect(arrow_row[1]).to be < 1
      expect(arrow_row[2]).to be >= 8
      expect(arrow_row[3]).to all(eq([48, 48]))
      icon_sizes = arrow_row[4].map { |size| size.delete_suffix('px').to_f }
      expect(icon_sizes.max - icon_sizes.min).to be < 1, arrow_row[4].inspect
      expect(arrow_row[5]).to eq('rgba(0, 0, 0, 0)')

      page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 870px; flex: 0 0 870px'")
      medium_layout = page.evaluate_script(<<~JS)
        (function() {
          var pagination = document.querySelector('.cozy-pagination-controls');
          var preferences = document.querySelector('.cozy-preferences-controls');
          var pageList = pagination.querySelector('.cozy-control:has(form.cozy-page-list-form)');
          pageList.style.setProperty('display', 'flex', 'important');
          pageList.style.visibility = 'visible';
          return [
            Array.from(pagination.children).map(function(control) { return control.getBoundingClientRect().top }),
            preferences.getBoundingClientRect().top,
            pagination.getBoundingClientRect().top
          ];
        })()
      JS
      expect(medium_layout[0].max - medium_layout[0].min).to be < 4
      expect(medium_layout[1]).to be > medium_layout[2]

      narrow_layouts = page.evaluate_script(<<~JS)
        [815, 832].map(function(width) {
          document.querySelector('.cozy-module-bottom').style.cssText = 'width: ' + width + 'px; flex: 0 0 ' + width + 'px';
          var pagination = document.querySelector('.cozy-pagination-controls');
          var preferences = document.querySelector('.cozy-preferences-controls');
          var tops = Array.from(pagination.children).map(function(control) { return control.getBoundingClientRect().top });
          return [
            Math.max.apply(null, tops) - Math.min.apply(null, tops),
            preferences.getBoundingClientRect().top - pagination.getBoundingClientRect().top
          ];
        })
      JS
      expect(narrow_layouts.map(&:first)).to all(be < 4)
      expect(narrow_layouts.map { |layout| layout[1] }).to all(be > 0)

      page.execute_script("document.querySelector('.cozy-module-bottom').style.cssText = 'width: 1440px; flex: 0 0 1440px'")
      expect(page.evaluate_script(<<~JS)).to be(true)
        (function() {
          var pagination = document.querySelector('.cozy-pagination-controls').getBoundingClientRect();
          var preferences = document.querySelector('.cozy-preferences-controls').getBoundingClientRect();
          return pagination.top === preferences.top;
        })()
      JS
    end

    it 'reserves page form space and keeps stacked controls within the row' do
      visit epub_path(id: file_set.id)
      page.driver.browser.manage.window.resize_to(320, 800)
      page.execute_script(<<~JS)
        var row = document.querySelector('#reader .cozy-panel-navigator > .cozy-panel-right');
        if (!row.querySelector('button.cozy-citation')) {
          var control = document.createElement('div');
          control.className = 'cozy-control';
          control.innerHTML = '<button class="button--sm cozy-citation">Cite</button>';
          row.querySelector('.cozy-preferences-controls').appendChild(control);
        }
      JS

      layout = page.evaluate_script(<<~JS)
        (function() {
          var row = document.querySelector('#reader .cozy-panel-navigator > .cozy-panel-right');
          var rowRect = row.getBoundingClientRect();
          var form = row.querySelector('form.cozy-page-list-form');
          var formRect = form.getBoundingClientRect();
          var formControl = form.parentElement;
          var otherControls = Array.from(row.querySelectorAll(
            '.cozy-pagination-controls > .cozy-control, .cozy-preferences-controls > .cozy-control'
          )).filter(function(control) {
            return control !== formControl && control.getBoundingClientRect().width > 0;
          });
          var otherWidths = otherControls.map(function(control) {
            return control.getBoundingClientRect().width;
          });
          var citation = row.querySelector('button.cozy-citation');
          var citationRect = citation && citation.getBoundingClientRect();
          var visibleRects = otherControls.map(function(control) {
            var rect = control.getBoundingClientRect();
            return [rect.left, rect.width];
          });
          formControl.style.display = 'none';
          formControl.setAttribute('aria-hidden', 'true');
          var hiddenRects = otherControls.map(function(control) {
            var rect = control.getBoundingClientRect();
            return [rect.left, rect.width];
          });
          formControl.style.removeProperty('display');
          formControl.setAttribute('aria-hidden', 'false');
          var maxShift = Math.max.apply(null, visibleRects.map(function(rect, index) {
            return Math.max(Math.abs(rect[0] - hiddenRects[index][0]), Math.abs(rect[1] - hiddenRects[index][1]));
          }));
          return [
            formRect.right <= rowRect.right + 1,
            form.querySelector('input').getBoundingClientRect().width,
            formRect.width,
            otherWidths,
            maxShift,
            citation ? citationRect.right <= rowRect.right + 1 : null,
            citation ? getComputedStyle(citation).marginLeft : null,
            form.querySelector('button').getBoundingClientRect().width
          ];
        })()
      JS

      expect(page).to have_css('#reader .cozy-citation', visible: :all)
      expect(layout[0]).to be(true)
      expect(layout[1]).to be >= 40
      expect(layout[3].length).to be >= 3
      expect(layout[2]).to be >= 96
      expect(layout[4]).to be < 1
      expect(layout[5]).to be(true)
      expect(layout[6]).to eq('0px')
      expect(layout[7]).to be >= 56
    end

    it 'centers the PDF rotate icon and page-list Go label in their buttons' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 320,
        height: 800,
        deviceScaleFactor: 1,
        mobile: false
      )

      layout = page.evaluate_script(<<~JS)
        (function() {
          var rotate = document.querySelector('#pageRotateCw');
          var icon = rotate.querySelector('i');
          var go = document.querySelector('.cozy-page-list-form button');
          var goRect = go.getBoundingClientRect();
          var range = document.createRange();
          range.selectNodeContents(go);
          var textRect = range.getBoundingClientRect();
          return [
            getComputedStyle(rotate).alignItems,
            getComputedStyle(rotate).justifyContent,
            getComputedStyle(icon).alignItems,
            getComputedStyle(icon).justifyContent,
            getComputedStyle(go).alignItems,
            getComputedStyle(go).justifyContent,
            Math.abs((textRect.left + textRect.width / 2) - (goRect.left + goRect.width / 2)),
            Math.abs((textRect.top + textRect.height / 2) - (goRect.top + goRect.height / 2))
          ];
        })()
      JS

      expect(layout[0]).to eq('center')
      expect(layout[1]).to eq('center')
      expect(layout[2]).to eq('center')
      expect(layout[3]).to eq('center')
      expect(layout[4]).to eq('center')
      expect(layout[5]).to eq('center')
      expect(layout[6]).to be < 1
      expect(layout[7]).to be < 1
    end

    it 'keeps primary controls visible and puts only overflowing tools in a compact More popout' do
      visit epub_path(id: file_set.id)
      page.driver.browser.manage.window.resize_to(1200, 500)

      expect(page).to have_css('#action-more', visible: true)
      expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="contents"]', visible: :all)
      expect(page).to have_css('.nm--toolbar [data-toolbar-pinned="search"]', visible: :all)
      expect(page).not_to have_css('#reader-toolbar-more-menu [data-toolbar-pinned="contents"]', visible: :all)
      expect(page).not_to have_css('#reader-toolbar-more-menu [data-toolbar-pinned="search"]', visible: :all)
      expect(page.evaluate_script("document.querySelector('.nm--toolbar').lastElementChild.id")).to eq('action-more')
      expect(page.evaluate_script("document.querySelector('#reader-toolbar-more-menu').children.length")).to be > 0

      find('#action-more').click
      expect(page).to have_css('#reader-toolbar-more-menu', visible: true)
      popout_styles = page.evaluate_script(<<~JS)
        (function() {
          var popout = document.querySelector('#reader-toolbar-more-menu');
          var styles = getComputedStyle(popout);
          return [popout.getBoundingClientRect().height, window.innerHeight, styles.display, styles.boxShadow];
        })()
      JS
      expect(popout_styles[0]).to be < popout_styles[1]
      expect(popout_styles[2]).to eq('grid')
      expect(popout_styles[3]).not_to eq('none')
      icon_offsets = page.evaluate_script(<<~JS)
        Array.from(document.querySelectorAll('#reader-toolbar-more-menu .cozy-control > button > i, #reader-toolbar-more-menu .cozy-control > a > i')).map(function(icon) {
          var iconRect = icon.getBoundingClientRect();
          var buttonRect = icon.parentElement.getBoundingClientRect();
          return Math.abs((iconRect.left + iconRect.width / 2) - (buttonRect.left + buttonRect.width / 2));
        })
      JS
      expect(icon_offsets).not_to be_empty
      expect(icon_offsets.max).to be < 1

      page.execute_script(<<~JS)
        var testButton = document.createElement('button');
        testButton.id = 'toolbar-more-test-button';
        testButton.textContent = 'Test';
        document.querySelector('#reader-toolbar-more-menu').appendChild(testButton);
      JS
      find('#toolbar-more-test-button').click
      expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)

      find('#action-more').click
      page.execute_script("document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))")
      expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)

      find('#action-more').click
      page.execute_script("document.body.dispatchEvent(new MouseEvent('click', { bubbles: true }))")
      expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)

      expect(page).to have_css('#reader iframe')
      expect(page.evaluate_script("!!document.querySelector('#reader iframe').contentDocument")).to be(true)
      find('#action-more').click
      page.execute_script(<<~JS)
        var frame = document.querySelector('#reader iframe');
        frame.contentDocument.dispatchEvent(new frame.contentWindow.PointerEvent('pointerdown', { bubbles: true }));
      JS
      expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)

      find('#action-more').click
      page.execute_script("document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }))")
      expect(page).to have_css('#action-more[aria-expanded="false"]')

      page.driver.browser.manage.window.resize_to(1200, 800)
      expect(page).to have_css('.nm--toolbar #action-info', visible: :all)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#action-more')).display")).to eq('none')
    end

    it 'fits the preferences panel to the reader width on mobile' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 320,
        height: 844,
        deviceScaleFactor: 1,
        mobile: false
      )

      find('#reader .cozy-preferences').click
      preferences_widths = page.evaluate_script(<<~JS)
        (function() {
          var preferences = document.querySelector('#reader .cozy-modal-preferences');
          return [
            document.querySelector('#reader').getBoundingClientRect().width,
            preferences.getBoundingClientRect().width,
            getComputedStyle(preferences).minWidth
          ];
        })()
      JS

      expect(preferences_widths[1]).to be <= preferences_widths[0]
      expect(preferences_widths[2]).to eq('0px')
    end

    it 'expands blocking dialogs to the reader width on mobile' do
      visit epub_path(id: file_set.id)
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
      info_widths = page.evaluate_script(<<~JS)
        (function() {
          var modal = document.querySelector('.nm--reader .cozy-modal[aria-hidden="false"]');
          var container = modal.querySelector('.modal__container');
          return [
            document.querySelector('#reader').getBoundingClientRect().width,
            container.getBoundingClientRect().width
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

    it 'opens social sharing links in a full-width blocking modal on mobile' do
      visit epub_path(id: file_set.id)
      page.driver.browser.manage.window.resize_to(390, 844)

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

    it 'closes the More toolbar when another reader panel opens' do
      visit epub_path(id: file_set.id)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride',
        width: 390,
        height: 320,
        deviceScaleFactor: 1,
        mobile: false
      )

      expect(page).to have_css('#action-more', visible: true)
      find('#action-more').click
      expect(page).to have_css('#reader-toolbar-more-menu', visible: true)

      page.execute_script(<<~JS)
        var annotationPanel = document.createElement('div');
        annotationPanel.id = 'test-annotation-panel';
        annotationPanel.setAttribute('aria-hidden', 'true');
        document.querySelector('.nm--panels').appendChild(annotationPanel);
        annotationPanel.setAttribute('aria-hidden', 'false');
      JS
      expect(page).not_to have_css('#reader-toolbar-more-menu', visible: true)
    end

    it 'keeps social sharing links compact on wider screens' do
      visit epub_path(id: file_set.id)
      page.driver.browser.manage.window.resize_to(1440, 900)

      find('.nm--toolbar .cozy-social-share').click
      modal_width = page.evaluate_script("document.querySelector('#reader .cozy-modal-social-share').getBoundingClientRect().width")

      expect(modal_width).to be <= 400
    end

    it 'keeps mobile search results available in the compact navigator' do
      visit epub_path(id: file_set.id)
      page.driver.browser.manage.window.resize_to(390, 844)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader')).gridColumnStart")).to eq('3')
      expect(page.evaluate_script("document.querySelector('#reader').getBoundingClientRect().width")).to be > 0
      status_font_sizes = page.evaluate_script("Array.from(document.querySelectorAll('.cozy-navigator-range__status')).map(function(status) { return getComputedStyle(status).fontSize })")
      expect(status_font_sizes).not_to be_empty
      expect(status_font_sizes).to all(eq('12px'))

      find('[data-toolbar-pinned="search"]').click
      fill_in 'Search in this text', with: 'ipsum'
      find('.cozy-search button[type="submit"]').click
      expect(page).to have_css('a.search-result', text: /ipsum/i)
      expect(page).not_to have_css('.cozy-modal-search a.search-result > i', text: /•/)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('.cozy-modal-search a.search-result > i')).fontWeight")).to eq('700')
      expect(page.evaluate_script("getComputedStyle(document.querySelector('.cozy-modal-search a.search-result')).flexDirection")).to eq('column')

      result_count = all('.cozy-modal-search a.search-result').length
      find('.cozy-modal-search a.search-result', match: :first).click

      expect(page).to have_css('.search-results-navigator:not([hidden])')
      expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result 1 of #{result_count}")
      expect(page).to have_css('.search-results-actions .search-results-open', text: 'Open all Search results')
      expect(page).not_to have_css('.cozy-modal-search', visible: true)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).display")).to eq('none')

      if result_count > 1
        expect(page).to have_css('.search-results-stepper .search-results-separator', count: 2)
        find('.search-results-previous').click
        expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result #{result_count} of #{result_count}")
        find('.search-results-next').click
        expect(page).to have_css('.search-results-navigator [role="status"]', text: "Result 1 of #{result_count}")
      else
        expect(page).not_to have_css('.search-results-previous')
        expect(page).not_to have_css('.search-results-next')
      end

      find('.search-results-open').click
      expect(page).to have_field('Search in this text', with: 'ipsum')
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

      find('.search-results-close').click
      expect(page).not_to have_css('.search-results-navigator:not([hidden])')
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#reader .cozy-panel-navigator')).display")).not_to eq('none')
      expect(page).to have_css('[data-toolbar-pinned="search"]:focus')
    end
  end

  context 'with the old reader layout' do
    before { allow(Flipflop).to receive(:use_new_reader_style_wherever_possible?).and_return(false) }

    it_behaves_like 'public OA monograph with pdf_ebook'
  end
end
