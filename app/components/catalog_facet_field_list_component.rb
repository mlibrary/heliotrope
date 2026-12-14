# frozen_string_literal: true

# Default facet list for the catalogs. Renders the same markup as the former catalog/_facet_limit partial
# (including the "more" modal link inside the list) using the Blacklight 7 component API, so it no longer
# depends on the deprecated partial-based facet helpers.
class CatalogFacetFieldListComponent < Blacklight::Component
  # @param [Blacklight::FacetFieldPresenter] facet_field
  # @param [Boolean, nil] layout false when rendering the dedicated "more" page, which has no facet card around it
  def initialize(facet_field:, layout: nil)
    @facet_field = facet_field
    @layout = layout == false ? Blacklight::FacetFieldNoLayoutComponent : Blacklight::FacetFieldComponent
  end

  def render?
    paginator&.items&.any?
  end

  private

    def paginator
      @facet_field.paginator
    end

    # Subclasses can reorder the items shown in the list, the "more" link depends on the original paginator.
    def display_paginator
      paginator
    end

    def facet_items
      config = @facet_field.facet_field
      item_presenter_class = config.item_presenter || Blacklight::FacetItemPresenter
      collection = display_paginator.items.map { |item| item_presenter_class.new(item, config, helpers, @facet_field.key) }
      config.fetch(:item_component, Blacklight::FacetItemComponent).with_collection(collection, wrapping_element: :li)
    end

    # The card's own "more" link is built from a presenter without a display facet, which is how
    # this has always rendered. The "more" link is rendered inside the list instead (see the template).
    def layout_presenter
      helpers.facet_field_presenter(@facet_field.facet_field, nil)
    end

    def more_facets?
      !paginator.last_page? && !@facet_field.in_modal?
    end

    def more_facets_path
      helpers.search_facet_path(id: @facet_field.key, monograph_id: more_facets_monograph_id)
    end

    def more_facets_monograph_id
      helpers.params[:monograph_id] || helpers.params[:id]
    end

    def more_facets_label
      t("more_#{@facet_field.key}_html", scope: 'blacklight.search.facets', default: :more_html, field_name: more_facets_field_label)
    end

    def more_facets_field_label
      @facet_field.facet_field.label.pluralize
    end
end
