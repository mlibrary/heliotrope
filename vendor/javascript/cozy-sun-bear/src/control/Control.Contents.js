import {Control} from './Control';
import {Reader} from '../reader/Reader';
import {Modal} from './Modal';
import * as DomUtil from '../dom/DomUtil';
import * as DomEvent from '../dom/DomEvent';

export var Contents = Control.extend({

  defaultTemplate: `<button class="button--sm" data-toggle="open" aria-label="Table of Contents"><i class="icon-align-left oi" data-glyph="align-left" title="Table of Contents" aria-hidden="true"></i></button>`,

  onAdd: function(reader) {
    var self = this;
    var container = this._container;
    if ( container ) {
      this._control = container.querySelector("[data-target=" + this.options.direction + "]");
    } else {

      var className = this._className(),
        options = this.options;

      container = DomUtil.create('div', className);

      var template = this.options.template || this.defaultTemplate;

      var body = new DOMParser().parseFromString(template, "text/html").body;
      while ( body.children.length ) {
        container.appendChild(body.children[0]);
      }
    }

    this._control = container.closest("[data-toggle=open]") || container.querySelector('[data-toggle="open"]');
    this._control.setAttribute('id', 'action-' + this._id);
    container.style.position = 'relative';

    this._bindEvents();

    return container;
  },

  _bindEvents() {
    var self = this;

    this._reader.on('updateContents', function(data) {

      DomEvent.on(this._control, 'click', function(event) {
        event.preventDefault();
        self._goto_interval = false;
        self._reader.tracking.action('contents/open');
        self._modal.activate(self._control);
      }, this);

      this._modal = this._reader.modal({
        template: `
${this.options.showPageList === false ? '' : `<div class="cozy-contents-toolbar button-group" role="tablist" aria-label="Contents and page navigation" aria-hidden="true" inert>
  <button id="cozy-contents-contentlist-tab" class="cozy-control button toggled" type="button" data-toggle="contentlist" role="tab" aria-selected="true" aria-controls="cozy-contents-contentlist-panel" tabindex="0">Table of Contents</button>
  <button id="cozy-contents-pagelist-tab" class="cozy-control button" type="button" data-toggle="pagelist" role="tab" aria-selected="false" aria-controls="cozy-contents-pagelist-panel" tabindex="-1">Page List</button>
</div>`}
<div class="cozy-contents-main">
  <div class="cozy-contents-contentlist" id="cozy-contents-contentlist-panel" ${this.options.showPageList === false ? '' : `role="tabpanel" aria-labelledby="cozy-contents-contentlist-tab" tabindex="0"`}>
    <ul></ul>
  </div>
  ${this.options.showPageList === false ? '' : `<div class="cozy-contents-pagelist" id="cozy-contents-pagelist-panel" role="tabpanel" aria-labelledby="cozy-contents-pagelist-tab" tabindex="0" hidden>
    ${this.options.showPageListForm === false ? '' : `<form>
      <label for="cozy-contents-pagelist-pagenum">Page Number</label>
      <input type="text" size="5" id="cozy-contents-pagelist-pagenum" />
      <button class="button--sm">Go</button>
      <p class="pagelist-error oi" data-glyph="target" role="alert"></p>
    </form>`}
    <ul></ul>
  </div>`}
</div>`.trim(),
        title: 'Contents',
        region: 'left',
        className: 'cozy-modal-contents',
        modalContainer: self.options.modalContainer,
        callbacks: {
          onShow: function() {},
          onClose: function (modal) {
            if (self._goto_interval) {
              self._reader.rendition.manager.container.setAttribute("tabindex", 0);
              self._reader.rendition.manager.container.focus();
            }
          }
        }});

      this._display = {};
      this._display.contentlist = this._modal._container.querySelector('.cozy-contents-contentlist');
      this._display.pagelist = this._modal._container.querySelector('.cozy-contents-pagelist');
      this._toolbar = this._modal._container.querySelector('.cozy-contents-toolbar');
      this._pageListError = this._modal.container.querySelector('.pagelist-error');

      if (this._toolbar) {
        this._setupAccessibleTabs(this._toolbar, [
          {
            button: this._toolbar.querySelector('[data-toggle="contentlist"]'),
            panel: this._modal._container.querySelector('#cozy-contents-contentlist-panel')
          },
          {
            button: this._toolbar.querySelector('[data-toggle="pagelist"]'),
            panel: this._modal._container.querySelector('#cozy-contents-pagelist-panel')
          }
        ], 'Contents and page navigation', (tab) => {
          this._reader.updateLiveStatus(`Displaying ${tab.button.textContent}`);
        });
      }

      this._modal.on('click', '.cozy-contents-pagelist form button', function(modal, target) {
        var form = target.parentNode;
        var input = form.querySelector('input[type="text"]');
        var value = input.value.trim();
        if ( value ) {
          var pageList = this._reader.pageList;
          var page = pageList.pageList.find((p) => { return ( p.pageLabel == value ) }) || false;
          if ( page ) {
            target = pageList.cfiFromPage(page.page);
            this._goto_interval = true;
            this._reader.tracking.action('contents/go/link');
            this._reader.display(target);
            if ( this.options.closePanel === false ) {
              return false;
            }
            return true;
          } else {
            var p = this._pageListError; // form.querySelector('.pagelist-error');
            var p1 = pageList.firstPageLabel;
            var p2 = pageList.lastPageLabel;
            p.innerHTML = `Please enter a page number between <strong>${p1}-${p2}</strong>.`;
          }
        }
      }.bind(this));

      this._modal.on('click', 'a[href]', function(modal, target) {
        target = target.getAttribute('data-href');
        this._goto_interval = true;
        this._reader.tracking.action('contents/go/link');
        this._reader.display(target);
        if ( this.options.closePanel === false ) {
          return false;
        }
        return true;
      }.bind(this));

      this._modal.on('closed', function() {
        if (self._pageListError) {
          self._pageListError.innerHTML = '';
        }
        self._reader.tracking.action('contents/close');
      });

      this._setupSkipLink();

      var parent = self._modal._container.querySelector('.cozy-contents-contentlist ul');
      var _process = function(items, tabindex, parent) {
        items.forEach(function(item) {
          var option = self._createOption(item, tabindex, parent);
          if ( item.subitems && item.subitems.length ) {
            _process(item.subitems, tabindex + 1, option);
          }
        })
      };
      _process(data.toc, 0, parent);

    }.bind(this))

    this._reader.on('updateLocations', (data) => {

      if ( this._reader.pageList && this._toolbar ) {
        this._toolbar.setAttribute('aria-hidden', 'false');
        this._toolbar.removeAttribute('inert');
      }

      if ( self._reader.pageList && self._display.pagelist ) {
        var parent = self._modal._container.querySelector('.cozy-contents-pagelist ul');
        for(var i = 0; i < self._reader.pageList.pages.length; i++) {
          var pg = self._reader.pageList.pages[i];
          var info = self._reader.pageList.pageList[i];
          var cfi = self._reader.pageList.locations[i];
          var item = {
            label: ( info.pageLabel || info.page ),
            href: cfi
          };
          var option = self._createOption(item, 0, parent);
        }
      }
    })
  },

  _setupAccessibleTabs: function(tablist, tabs, label, onSelect) {
    if (!tablist || tablist.dataset.accessibleTabsInitialized === 'true') {
      return;
    }

    tabs = tabs.filter(function(tab) {
      return tab.button && tab.panel && !tab.button.hidden &&
        window.getComputedStyle(tab.button).display !== 'none';
    });
    if (!tabs.length) {
      return;
    }

    tablist.setAttribute('role', 'tablist');
    tablist.setAttribute('aria-label', label);

    var selectedIndex = tabs.findIndex(function(tab) {
      return tab.button.getAttribute('aria-selected') === 'true' ||
        tab.button.classList.contains('toggled') ||
        (!tab.panel.hidden && !tab.panel.classList.contains('hidden'));
    });
    if (selectedIndex < 0) {
      selectedIndex = 0;
    }
    tabs.forEach(function(tab) {
      tab.button.type = 'button';
      tab.button.setAttribute('role', 'tab');
      tab.panel.setAttribute('role', 'tabpanel');
      tab.panel.setAttribute('tabindex', '0');
      if (!tab.button.id) {
        tab.button.id = 'reader-tab-' + tabs.indexOf(tab);
      }
      if (!tab.panel.id) {
        tab.panel.id = tab.button.id + '-panel';
      }
      tab.button.setAttribute('aria-controls', tab.panel.id);
      tab.panel.setAttribute('aria-labelledby', tab.button.id);
    });

    function updateOrientation() {
      var isVertical = window.getComputedStyle(tablist).flexDirection.indexOf('column') === 0;
      tablist.setAttribute('aria-orientation', isVertical ? 'vertical' : 'horizontal');
    }

    function updateRovingTabIndex(index) {
      tabs.forEach(function(tab, tabIndex) {
        tab.button.setAttribute('tabindex', tabIndex === index ? '0' : '-1');
      });
    }

    function selectTab(index, moveFocus, notify) {
      selectedIndex = index;
      updateRovingTabIndex(index);
      tabs.forEach(function(tab, tabIndex) {
        var selected = tabIndex === index;
        tab.button.setAttribute('aria-selected', selected ? 'true' : 'false');
        tab.button.classList.toggle('toggled', selected);
        tab.panel.hidden = !selected;
        tab.panel.classList.toggle('hidden', !selected);
      });
      if (notify && onSelect) {
        onSelect(tabs[index], index);
      }
      if (moveFocus) {
        tabs[index].button.focus();
      }
    }

    function focusTab(index) {
      updateRovingTabIndex(index);
      tabs[index].button.focus();
    }

    function tabIndexFromTarget(target) {
      var element = target && (target.nodeType === 1 ? target : target.parentElement);
      var tab = element && element.closest('[role="tab"]');
      return tab && tablist.contains(tab) ? tabs.findIndex(function(item) {
        return item.button === tab;
      }) : -1;
    }

    tablist.addEventListener('click', function(event) {
      var index = tabIndexFromTarget(event.target);
      if (index >= 0) {
        event.preventDefault();
        selectTab(index, true, true);
      }
    });

    tablist.addEventListener('keydown', function(event) {
      var index = tabIndexFromTarget(event.target);
      if (index < 0) {
        return;
      }

      var isVertical = window.getComputedStyle(tablist).flexDirection.indexOf('column') === 0;
      var targetIndex = null;
      if (event.key === (isVertical ? 'ArrowUp' : 'ArrowLeft')) {
        targetIndex = (index + tabs.length - 1) % tabs.length;
      } else if (event.key === (isVertical ? 'ArrowDown' : 'ArrowRight')) {
        targetIndex = (index + 1) % tabs.length;
      } else if (event.key === 'Home') {
        targetIndex = 0;
      } else if (event.key === 'End') {
        targetIndex = tabs.length - 1;
      }

      if (targetIndex !== null) {
        event.preventDefault();
        focusTab(targetIndex);
      }
    });

    tablist.addEventListener('focusout', function(event) {
      if (!event.relatedTarget || event.relatedTarget.nodeType !== 1 || !tablist.contains(event.relatedTarget)) {
        updateRovingTabIndex(selectedIndex);
      }
    });

    updateOrientation();
    window.addEventListener('resize', updateOrientation);
    tablist.dataset.accessibleTabsInitialized = 'true';
    selectTab(selectedIndex, false, false);
  },

  _createOption(chapter, tabindex, parent) {

    function pad(value, length) {
      return (value.toString().length < length) ? pad("-"+value, length):value;
    }
    var option = DomUtil.create('li');
    if ( chapter.href ) {
      var anchor = DomUtil.create('a', null, option);
      if ( chapter.html ) {
        anchor.innerHTML = chapter.html;
      } else {
        anchor.textContent = chapter.label;
      }
      // var tab = pad('', tabindex); tab = tab.length ? tab + ' ' : '';
      // option.textContent = tab + chapter.label;
      anchor.setAttribute('href', chapter.href);
      anchor.setAttribute('data-href', chapter.href);
    } else {
      var span = DomUtil.create('span', null, option);
      span.textContent = chapter.label;
    }

    if ( parent.tagName === 'LI' ) {
      // need to nest
      var tmp = parent.querySelector('ul');
      if ( ! tmp ) {
        tmp = DomUtil.create('ul', null, parent);
      }
      parent = tmp;
    }

    parent.appendChild(option);
    return option;
  },

  _setupSkipLink: function() {
    if ( ! this.options.skipLink ) { return; }

    var target = document.querySelector(this.options.skipLink);
    if ( ! target ) { return; }

    var link = document.createElement('a');
    link.textContent = 'Skip to contents';
    link.setAttribute('href', '#action-' + this._id);

    var ul = target.querySelector('ul');
    if ( ul ) {
      // add to list
      target = document.createElement('li');
      ul.appendChild(target);
    }
    target.appendChild(link);
    link.addEventListener('click', function(event) {
      event.preventDefault();
      event.stopPropagation();
      this._control.click();
    }.bind(this))

  },

  EOT: true
});

export var contents = function(options) {
  return new Contents(options);
};
