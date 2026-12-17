import {Control} from './Control';

export var PageList = Control.extend({
  options: {
    allowPdfPageNumbers: false
  },

  defaultTemplate: `
<form class="cozy-page-list-form">
  <label class="u-screenreader" for="cozy-page-list-pagenum">Page Number</label>
  <input type="text" size="8" id="cozy-page-list-pagenum" placeholder="page number" autocomplete="off" />
  <button class="button--sm" type="submit">Go</button>
</form>`.trim(),

  onAdd: function(reader) {
    var container = document.createElement('div');
    container.className = this._className();
    container.style.display = this.options.allowPdfPageNumbers ? '' : 'none';
    container.setAttribute('aria-hidden', this.options.allowPdfPageNumbers ? 'false' : 'true');
    container.setAttribute('aria-busy', this.options.allowPdfPageNumbers ? 'true' : 'false');
    var body = new DOMParser().parseFromString(this.options.template || this.defaultTemplate, 'text/html').body;
    while (body.children.length) {
      container.appendChild(body.children[0]);
    }

    this._form = container.querySelector('form');
    this._input = this._form.querySelector('input[type="text"]');
    this._button = this._form.querySelector('button');
    this._input.disabled = true;
    this._button.disabled = true;
    this._loadingStatus = document.createElement('span');
    this._loadingStatus.className = 'u-screenreader cozy-page-list-loading';
    this._loadingStatus.setAttribute('role', 'status');
    this._loadingStatus.setAttribute('aria-live', 'polite');
    if (this.options.region) {
      reader.getControlRegion(this.options.region).appendChild(this._loadingStatus);
    } else {
      container.appendChild(this._loadingStatus);
    }

    if (this.options.allowPdfPageNumbers) {
      window.setTimeout(function() {
        if (this._container && this._container.getAttribute('aria-busy') === 'true') {
          this._loadingStatus.textContent = 'Loading page navigation...';
        }
      }.bind(this), 0);
    }

    this._bindEvents();
    return container;
  },

  _bindEvents: function() {
    this._form.addEventListener('submit', function(event) {
      event.preventDefault();
      this._goToPage();
    }.bind(this));

    this._reader.on('updateContents', function() {
      this._setLoadingState(this.options.allowPdfPageNumbers || this._reader.pageList);
    }.bind(this));

    this._reader.on('updateLocations', function() {
      if (!this._reader.pageList &&
          !(this.options.allowPdfPageNumbers && this._pdfPageCount())) {
        this._setLoadingState(false);
        return;
      }

      this._container.style.display = '';
      this._container.setAttribute('aria-hidden', 'false');
      this._container.setAttribute('aria-busy', 'false');
      this._input.disabled = false;
      this._button.disabled = false;
      this._loadingStatus.textContent = '';
    }.bind(this));
  },

  _setLoadingState: function(available) {
    this._container.style.display = available ? '' : 'none';
    this._container.setAttribute('aria-hidden', available ? 'false' : 'true');
    this._container.setAttribute('aria-busy', available ? 'true' : 'false');
    this._input.disabled = true;
    this._button.disabled = true;
    this._loadingStatus.textContent = available ? 'Loading page navigation...' : '';
  },

  _pdfPageCount: function() {
    var locations = this._reader.locations;
    return locations && Number.isInteger(locations.total) && locations.total > 0 ? locations.total : false;
  },

  _goToPage: function() {
    var value = this._input.value.trim();

    if (!this._reader.pageList) {
      if (!this.options.allowPdfPageNumbers) {
        return false;
      }

      var totalPages = this._pdfPageCount();
      var pageNumber = Number(value);
      var validPage = /^\d+$/.test(value) && pageNumber >= 1 && pageNumber <= totalPages;

      if (!validPage) {
        var pdfMessage = `Please enter a page number between 1-${totalPages}.`;
        window.alert(pdfMessage);
        this._reader.updateLiveStatus(pdfMessage);
        return false;
      }

      this._reader.gotoPage(pageNumber);
      return true;
    }

    var page = value && this._reader.pageList.pageList.find(function(item) {
      return item.pageLabel == value;
    });

    if (!page) {
      var message = `Please enter a page number between ${this._reader.pageList.firstPageLabel}-${this._reader.pageList.lastPageLabel}.`;
      window.alert(message);
      this._reader.updateLiveStatus(message);
      return false;
    }

    this._reader.display(this._reader.pageList.cfiFromPage(page.page));
    return true;
  },

  EOT: true
});

export var pageList = function(options) {
  return new PageList(options);
};


