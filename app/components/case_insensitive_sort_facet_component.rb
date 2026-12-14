# frozen_string_literal: true

# HELIO-3111 Facet list that sorts its values case-insensitively. Used by the monograph and admin catalogs.
class CaseInsensitiveSortFacetComponent < CatalogFacetFieldListComponent
  private

    def display_paginator
      helpers.case_insensitive_sort_facet(paginator)
    end

    def more_facets_monograph_id
      helpers.assigns['monograph_presenter']&.id
    end

    def more_facets_field_label
      @facet_field.facet_field.label
    end
end
