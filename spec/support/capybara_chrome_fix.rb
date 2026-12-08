# frozen_string_literal: true

module ClearStorageWithoutWildcardOrigin
  private

    def execute_cdp(cmd, params = {})
      return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

      types = params[:storageTypes].to_s.split(",")
      super("Network.clearBrowserCookies") if types.delete("cookies")

      origin = Capybara.current_session.server&.base_url
      return unless origin && types.any?

      super(cmd, params.merge(origin: origin, storageTypes: types.join(",")))
    end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ClearStorageWithoutWildcardOrigin)
