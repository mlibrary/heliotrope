# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationCatalogController, type: :controller do
  describe 'search parameter limits on PressCatalogController' do
    controller(PressCatalogController) do
      # Stub out press/auth callbacks so we isolate the ApplicationCatalogController guard
      skip_before_action :load_press, raise: false
      skip_before_action :load_actor_product_ids, raise: false
      skip_before_action :load_allow_read_product_ids, raise: false
      skip_before_action :conditional_blacklight_configuration, raise: false
      skip_before_action :wayfless_redirect_to_shib_login, raise: false
      skip_after_action :add_counter_stat, raise: false

      def index
        head :ok
      end

      def facet
        head :ok
      end
    end

    before do
      routes.draw do
        get 'index' => 'press_catalog#index'
        get 'facet' => 'press_catalog#facet'
      end
    end

    context 'when within allowed limits' do
      it 'allows normal pagination and facet combinations' do
        get :index, params: {
          page: 100,
          f: {
            subject_sim: %w[History Art],
            creator_sim: ['Doe, Jane'],
            publisher_sim: ['UMich'],
            language_sim: ['English']
          }
        }

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when pagination exceeds MAX_SEARCH_PAGE' do
      it 'returns 400 Bad Request' do
        get :index, params: { page: ApplicationCatalogController::MAX_SEARCH_PAGE + 1 }

        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('Requested page exceeds maximum search depth.')
      end
    end

    context 'when facet fields exceed MAX_FACET_FIELDS' do
      it 'returns 429 Too Many Requests on :index' do
        excessive_fields = (1..(ApplicationCatalogController::MAX_FACET_FIELDS + 1)).each_with_object({}) do |i, hash|
          hash["facet_#{i}_sim"] = ["value_#{i}"]
        end

        get :index, params: { f: excessive_fields }

        expect(response).to have_http_status(:too_many_requests)
        expect(response.body).to include('Too many facet filters applied.')
      end

      it 'returns 429 Too Many Requests on :facet' do
        excessive_fields = (1..(ApplicationCatalogController::MAX_FACET_FIELDS + 1)).each_with_object({}) do |i, hash|
          hash["facet_#{i}_sim"] = ["value_#{i}"]
        end

        get :facet, params: { f: excessive_fields }

        expect(response).to have_http_status(:too_many_requests)
      end
    end

    context 'when total facet values exceed MAX_FACET_VALUES' do
      it 'returns 429 Too Many Requests even with a single facet field' do
        excessive_values = (1..(ApplicationCatalogController::MAX_FACET_VALUES + 1)).map { |i| "Subject #{i}" }

        get :index, params: { f: { subject_sim: excessive_values } }

        expect(response).to have_http_status(:too_many_requests)
      end
    end
  end

  describe 'AdminCatalogController bypass' do
    controller(AdminCatalogController) do
      skip_before_action :require_platform_admin

      def index
        head :ok
      end
    end

    before do
      routes.draw do
        get 'index' => 'admin_catalog#index'
      end
    end

    it 'allows admins to exceed MAX_SEARCH_PAGE and MAX_FACET_FIELDS' do
      excessive_fields = (1..(ApplicationCatalogController::MAX_FACET_FIELDS + 3)).each_with_object({}) do |i, hash|
        hash["facet_#{i}_sim"] = ["value_#{i}"]
      end

      get :index, params: {
        page: ApplicationCatalogController::MAX_SEARCH_PAGE + 50,
        f: excessive_fields
      }

      expect(response).to have_http_status(:ok)
    end
  end
end
