# frozen_string_literal: true

require 'rails_helper'
require 'rake'

RSpec.describe Rake::Task, "heliotrope:weekly_counter_traffic_report" do
  around do |example|
    original_application = Rake.application
    Rake.application = Rake::Application.new
    described_class.define_task(:environment)
    load Rails.root.join("lib", "tasks", "weekly_counter_traffic_report.rake")
    example.run
  ensure
    Rake.application = original_application
  end

  it "enqueues the Eastern calendar date so a delayed job reports the intended week" do
    allow(WeeklyCounterTrafficReportJob).to receive(:perform_later)
    travel_to(Time.utc(2026, 12, 13, 4, 30)) do
      described_class["heliotrope:weekly_counter_traffic_report"].invoke
    end

    expect(WeeklyCounterTrafficReportJob).to have_received(:perform_later).with("2026-12-12")
  end
end
