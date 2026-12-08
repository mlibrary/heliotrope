import {Class} from '../core/Class';
import {Reader} from '../reader/Reader';
import * as Util from '../core/Util';
import * as DomUtil from '../dom/DomUtil';
import * as DomEvent from '../dom/DomEvent';

import assign from 'lodash/assign';

var activeModal;
var modals = [];
var dismissModalListener = false;

// from https://github.com/ghosh/micromodal/blob/master/src/index.js
const FOCUSABLE_ELEMENTS = [
    'a[href]',
    'area[href]',
    'input:not([disabled]):not([type="hidden"])',
    'select:not([disabled])',
    'textarea:not([disabled])',
    'button:not([disabled])',
    'iframe',
    'object',
    'embed',
    '[contenteditable]',
    '[tabindex]:not([tabindex^="-"])'
  ];

const ACTIONABLE_ELEMENTS = [
    'a[href]',
    'area[href]',
    'input[type="submit"]:not([disabled])',
    'button:not([disabled])'
  ];

export var Modal = Class.extend({
  options: {
    // @option region: String = 'topright'
    // The region of the control (one of the reader edges). Possible values are `'left' ad 'right'`
    region: 'left',
    fraction: 0,
    width: null,
    className: {},
    actions: null,
    callbacks: { onShow: function() {}, onClose: function() {} },
    handlers: {}
  },

  initialize: function (options) {
    options = Util.setOptions(this, options);
    this._id = (new Date()).getTime() + '-' + parseInt(Math.random((new Date()).getTime()) * 1000, 10);
    this._initializedEvents = false;
    this.callbacks = assign({}, this.options.callbacks);
    this.actions = this.options.actions ? assign({}, this.options.actions) : null;
    this.handlers = assign({}, this.options.handlers);
    if ( typeof(this.options.className) == 'string' ) {
      this.options.className = { container: this.options.className };
    }
  },

  addTo: function(reader) {
    var self = this;
    this._reader = reader;
    var template = this.options.template;

    var panelHTML = `<div class="cozy-modal modal-slide ${this.options.region || 'left'}" id="modal-${this._id}" aria-labelledby="modal-${this._id}-title" role="dialog" aria-describedby="modal-${this._id}-content" aria-hidden="true">
      <div class="modal__overlay" tabindex="-1" data-modal-close>
        <div class="modal__container ${this.options.className.container ? this.options.className.container : ''}" role="dialog" aria-modal="true" aria-labelledby="modal-${this._id}-title" aria-describedby="modal-${this._id}-content" id="modal-${this._id}-container">
          <div role="document">
            <header class="modal__header">
              <h3 class="modal__title" id="modal-${this._id}-title">${this.options.title}</h3>
              <button class="modal__close" aria-label="Close modal" aria-controls="modal-${this._id}-container" data-modal-close></button>
            </header>
          <main class="modal__content ${this.options.className.main ? this.options.className.main : ''}" id="modal-${this._id}-content">
            ${template}
          </main>`;

    if ( this.options.actions ) {
      panelHTML += '<footer class="modal__footer">'
      for(var i in this.options.actions) {
        var action = this.options.actions[i];
        var button_cls = action.className || 'button--default';
        panelHTML += `<button id="action-${this._id}-${i}" class="button button--inline ${button_cls}">${action.label}</button>`;
      }
      panelHTML += '</footer>';
    }

    panelHTML += '</div></div></div></div>';

    var body = new DOMParser().parseFromString(panelHTML, "text/html").body;

    var modalContainer = this.options.modalContainer || reader._container;
    this.modal = modalContainer.appendChild(body.children[0]);
    this._container = this.modal; // compatibility
    modals.push(this);

    this.container = this.modal.querySelector('.modal__container');
    this._bindEvents();
    return this;
  },

  _bindEvents: function() {
    var self = this;
    this.onClick = this.onClick.bind(this);
    this.onKeydown = this.onKeydown.bind(this);
    this.onModalTransition = this.onModalTransition.bind(this);

    this.modal.addEventListener('transitionend', function() {
    }.bind(this));

    // bind any actions
    if ( this.actions ) {
      for(var i in this.actions) {
        let action = this.actions[i];
        let button_id = '#action-' + this._id + '-' + i;
        let button = this.modal.querySelector(button_id);
        if ( button ) {
          DomEvent.on(button, 'click', function(event) {
            event.preventDefault();
            action.callback(event);
            if ( action.close ) {
              self.closeModal();
            }
          })
        }
      }
    }
  },

  deactivate: function(restoreFocus) {
    this.closeModal(restoreFocus);
  },

  closeModal: function(restoreFocus) {
    if ( restoreFocus === undefined ) { restoreFocus = true; }
    this.modal.setAttribute('aria-hidden', 'true');
    this._setPanelState(false);
    this.removeEventListeners();
    if ( this.activeElement && this.activeElement.classList ) {
      this.activeElement.classList.remove('reader-panel-active');
    }
    if (activeModal === this) {
      activeModal = undefined;
    }
    if ( restoreFocus && this.activeElement ) {
      this.activeElement.focus();
    }
    this.callbacks.onClose(this.modal);
  },

  showModal: function(triggeringElement) {
    if ( triggeringElement && triggeringElement.focus ) {
      triggeringElement.focus();
    }
    this.activeElement = triggeringElement || document.activeElement
    if ( this.activeElement && this.activeElement.classList && this.activeElement.matches('button, a') ) {
      this.activeElement.classList.add('reader-panel-active');
    }
    this._resize();
    this.modal.setAttribute('aria-hidden', 'false')
    this._setPanelState(true);
    this.setFocusToFirstNode()
    this.addEventListeners()
    this.callbacks.onShow(this.modal)
  },

  activate: function(triggeringElement) {
    if (activeModal === this) {
      return this.deactivate();
    }

    modals.forEach(function(modal) {
      if (modal !== this && modal.modal && modal.modal.getAttribute('aria-hidden') === 'false') {
        modal.deactivate(false);
      }
    }.bind(this));

    activeModal = this;
    return this.showModal(triggeringElement);
  },

  _setPanelState: function(open) {
    if (!this.options.modalContainer || !this.options.modalContainer.classList.contains('nm--panels')) {
      return;
    }

    this.options.modalContainer.setAttribute('data-modal-activated', open ? 'true' : 'false');
    var readerContainer = this.options.modalContainer.closest('#epub.too');
    if (readerContainer) {
      readerContainer.classList.toggle('panels-open', open);
      if (!readerContainer.hasAttribute('data-reader-resize-observed')) {
        window.dispatchEvent(new Event('resize'));
      }
    }
  },

  addEventListeners: function () {
    // --- do we need touch listeners?
    // this.modal.addEventListener('touchstart', this.onClick)
    // this.modal.addEventListener('touchend', this.onClick)
    this.modal.addEventListener('click', this.onClick)
    document.addEventListener('keydown', this.onKeydown)
    'webkitTransitionEnd otransitionend oTransitionEnd msTransitionEnd transitionend'.split(' ').forEach(function(event) {
      this.modal.addEventListener(event, this.onModalTransition);
    }.bind(this))
  },

  removeEventListeners: function () {
    this.modal.removeEventListener('touchstart', this.onClick)
    this.modal.removeEventListener('click', this.onClick)
    'webkitTransitionEnd otransitionend oTransitionEnd msTransitionEnd transitionend'.split(' ').forEach(function(event) {
      this.modal.removeEventListener(event, this.onModalTransition);
    }.bind(this))
    document.removeEventListener('keydown', this.onKeydown)
  },

  _resize: function() {
    var container = this._reader._container;
    this.container.style.height = container.offsetHeight + 'px';
    // console.log("AHOY MODAL", this.container.style.height);
    if ( ! this.options.className.container  ) {
      this.container.style.width = this.options.width || parseInt(container.offsetWidth * this.options.fraction) + 'px';
    }

    var header = this.container.querySelector('header');
    var footer = this.container.querySelector('footer');
    var main = this.container.querySelector('main');
    var height = this.container.clientHeight - header.clientHeight;
    if ( footer ) {
      height -= footer.clientHeight;
    }
    main.style.height = height + 'px';
  },

  getFocusableNodes: function() {
    // Query only within the modal container, not the entire modal (which includes the overlay)
    const nodes = this.container.querySelectorAll(FOCUSABLE_ELEMENTS);

    // Filter to only include elements that are actually tabbable (visible and not tabindex="-1")
    const tabbableNodes = Array.from(nodes).filter(function(node) {
      // Check if element is visible
      if (node.offsetParent === null && node.tagName !== 'AREA') {
        return false;
      }

      // Check if element has tabindex="-1"
      if (node.getAttribute('tabindex') === '-1') {
        return false;
      }

      return true;
    });

    return tabbableNodes;
  },

  setFocusToFirstNode: function() {
    var focusableNodes = this.getFocusableNodes();
    if ( focusableNodes.length ) {
      focusableNodes[0].focus({ preventScroll: true });
      this._lastFocusedIndex = 0;
    } else {
      var fallbackContainer = this._container;
      if (fallbackContainer) {
        if (!fallbackContainer.hasAttribute('tabindex')) {
          fallbackContainer.setAttribute('tabindex', '-1');
        }
        fallbackContainer.focus();
      }
      this._lastFocusedIndex = -1;
    }
  },

  getActionableNodes: function() {
    const nodes = this.modal.querySelectorAll(ACTIONABLE_ELEMENTS);
    return Object.keys(nodes).map((key) => nodes[key]);
  },

  onKeydown: function(event) {
    if ( event.keyCode == 27 ) { this.closeModal(); }
    if ( event.keyCode == 9 ) {
      this.maintainFocus(event);
    }
  },

  onClick: function(event) {

    var closeAfterAction = false;
    var target = event.target;

    // As far as I can tell, the code below isn't catching direct clicks on
    // items with class='data-modal-close' as they're not ACTIONABLE_ELEMENTS.
    // Adding them to ACTIONABLE_ELEMENTS causes undesirable behavior where
    // their child items also close the modal thanks to the loop below.
    // Children of .modal__overlay include the modal header, border area and
    // padding. We don't want clicks on these closing the modal.
    // Just close the modal now for direct clicks on a '.data-modal-close'.
    if (target.hasAttribute('data-modal-close')) {
      this.fire('closed');
      this.closeModal();
      return;
    }

    // if the target isn't an actionable type, walk the DOM until
    // one is found
    var actionableNodes = this.getActionableNodes();
    while ( actionableNodes.indexOf(target) < 0 && target != this.modal ) {
      target = target.parentElement;
    }

    // no target found, punt
    if ( actionableNodes.indexOf(target) < 0 ) {
      return;
    }

    if (this.handlers.click) {
      var did_match = false;
      for(var selector in this.handlers.click) {
        if ( target.matches(selector) ) {
          closeAfterAction = this.handlers.click[selector](this, target);
          break;
        }
      }
    }

    if (closeAfterAction || target.hasAttribute('data-modal-close')) this.closeModal();

    event.preventDefault();
  },

  onModalTransition: function(event) {
    if ( this.modal.getAttribute('aria-hidden') == 'true' ) {
      this._reader.fire('modal-closed');
    } else {
      this._reader.fire('modal-opened');
    }
  },

  on: function(event, selector, handler) {
    if (! this.handlers[event] ) {
      this.handlers[event] = {};
    }
    if (typeof(selector) == 'function') {
      handler = selector;
      selector = '*';
    }
    this.handlers[event][selector] = handler;
  },

  fire: function(event) {
    if ( this.handlers[event] && this.handlers[event]['*'] ) {
      this.handlers[event]['*'](this);
    }
  },

  maintainFocus: function(event) {
    var focusableNodes = this.getFocusableNodes();
    var focusedItemIndex = focusableNodes.indexOf(document.activeElement);

    // Handle the case where focus has escaped or is on a non-focusable element
    // This happens in Firefox when the <main> element itself gets focused
    if (focusedItemIndex === -1) {
      if (focusableNodes.length === 0) {
        // No focusable nodes available; fall back to the modal container
        var fallbackContainer = this._container;
        if (fallbackContainer) {
          if (!fallbackContainer.hasAttribute('tabindex')) {
            fallbackContainer.setAttribute('tabindex', '-1');
          }
          fallbackContainer.focus();
        }
        event.preventDefault();
        return;
      }

      // Check if we have a previous focus index stored
      var targetIndex = 0; // default to first element

      if (this._lastFocusedIndex !== undefined && this._lastFocusedIndex >= 0) {
        // Use tab direction to determine next element
        if (event.shiftKey) {
          // Shift+Tab - go to previous element
          targetIndex = this._lastFocusedIndex - 1;
          if (targetIndex < 0) {
            targetIndex = focusableNodes.length - 1; // wrap to last
          }
        } else {
          // Tab - go to next element
          targetIndex = this._lastFocusedIndex + 1;
          if (targetIndex >= focusableNodes.length) {
            targetIndex = 0; // wrap to first
          }
        }
      } else {
        // No previous index, use direction to decide
        if (event.shiftKey) {
          targetIndex = focusableNodes.length - 1; // Shift+Tab goes to last
        } else {
          targetIndex = 0; // Tab goes to first
        }
      }

      focusableNodes[targetIndex].focus();
      this._lastFocusedIndex = targetIndex;
      event.preventDefault();
      return;
    }

    // Store the current valid focus index for next time
    this._lastFocusedIndex = focusedItemIndex;

    if (event.shiftKey && focusedItemIndex === 0) {
      focusableNodes[focusableNodes.length - 1].focus()
      this._lastFocusedIndex = focusableNodes.length - 1;
      event.preventDefault()
    }

    if (!event.shiftKey && focusedItemIndex === focusableNodes.length - 1) {
      focusableNodes[0].focus()
      this._lastFocusedIndex = 0;
      event.preventDefault()
    }
  },

  update: function(options) {
    if ( options.title ) {
      this.options.title = options.title;
      var titleEl = this.container.querySelector('.modal__title');
      titleEl.innerText = options.title;
    }

    if (options.fraction) {
      this.options.fraction = options.fraction;
      this.container.style.width = parseInt(this.container.offsetWidth * this.options.fraction) + 'px';
    }
  },

  EOT: true
});

Reader.include({
  modal: function (options) {
    var modal = new Modal(options);
    return modal.addTo(this);
    // return this;
  },

  popup: function(options) {
    options = assign({title: 'Info', fraction: 1.0}, options);

    if ( ! this._popupModal ) {
      this._popupModal = this.modal({
        title: options.title,
        region: 'full',
        template: '<div style="height: 100%; width: 100%"></div>',
        fraction: options.fraction || 1.0,
        actions: [
            { label: 'Close', callback: function(event) { }, close: true },
        ]
      })
    } else {
      this._popupModal.update({ title: options.title, fraction: options.fraction });
    }

    var iframe;
    var modalDiv = this._popupModal.container.querySelector('main > div');
    var iframe = modalDiv.querySelector('iframe');
    if ( iframe ) {
      modalDiv.removeChild(iframe);
    }
    iframe = document.createElement('iframe');
    iframe.style.width = '100%';
    iframe.style.height = '100%';
    iframe.setAttribute('title', options.title);
    if (options.allowFullscreen) {
      iframe.setAttribute('allow', 'fullscreen');
      iframe.setAttribute('allowfullscreen', '');
    }
    iframe = modalDiv.appendChild(iframe);

    if ( options.onLoad ) {
      iframe.addEventListener('load', function() {
        options.onLoad(iframe.contentDocument, this._popupModal);
      }.bind(this));
    }

    if ( options.srcdoc ) {
      if ("srcdoc" in iframe) {
        iframe.srcdoc = options.srcdoc;
      } else {
        iframe.contentDocument.open();
        iframe.contentDocument.write(options.srcdoc);
        iframe.contentDocument.close();
      }
    } else if ( options.href ) {
      iframe.setAttribute('src', options.href);
    }

    this._popupModal.activate();

  },

  EOT: true
});
