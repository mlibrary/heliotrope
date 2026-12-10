# frozen_string_literal: true

# Facet list of a monograph's sections, shown in the order the sections appear in the book.
class SectionFacetComponent < CatalogFacetFieldListComponent
  private

    def display_paginator
      helpers.reorder_section_facet(helpers.assigns['monograph_presenter'], paginator)
    end

    def more_facets_monograph_id
      helpers.assigns['monograph_presenter']&.id
    end

    def more_facets_field_label
      @facet_field.facet_field.label
    end
end
