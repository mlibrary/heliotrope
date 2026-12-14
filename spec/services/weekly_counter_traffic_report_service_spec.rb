# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WeeklyCounterTrafficReportService::Report do
  let(:zone) { ActiveSupport::TimeZone["America/Detroit"] }

  def event(time, **attributes)
    CounterReport.create!({ press: 1, access_type: "Controlled", created_at: time }.merge(attributes))
  end

  it "counts raw events for the four agreed weeks without double-counting requests as investigations" do
    event(zone.local(2026, 12, 6), request: 1, investigation: 1, institution: 0)
    event(zone.local(2026, 12, 12, 23, 59, 59), request: nil, investigation: 1, institution: 1)
    event(zone.local(2026, 12, 10), search: 1, institution: 1)
    event(zone.local(2026, 12, 10), request: 0, investigation: 1, institution: 1)
    event(zone.local(2026, 12, 13), request: 1)
    event(zone.local(2026, 12, 5, 23, 59, 59), search: 1)
    event(zone.local(2025, 12, 7), request: 1)
    event(zone.local(2024, 12, 14, 23, 59, 59), investigation: 1)

    periods = described_class.new("2026-12-13").periods

    expect(periods).to eq([
      { label: "Last week", start_date: Date.new(2026, 12, 6), end_date: Date.new(2026, 12, 12),
        requests: 1, investigations: 1, searches: 1, world_requests: 1 },
      { label: "Previous week", start_date: Date.new(2026, 11, 29), end_date: Date.new(2026, 12, 5),
        requests: 0, investigations: 0, searches: 1, world_requests: 0 },
      { label: "Same week, one year ago", start_date: Date.new(2025, 12, 7), end_date: Date.new(2025, 12, 13),
        requests: 1, investigations: 0, searches: 0, world_requests: 0 },
      { label: "Same week, two years ago", start_date: Date.new(2024, 12, 8), end_date: Date.new(2024, 12, 14),
        requests: 0, investigations: 1, searches: 0, world_requests: 0 }
    ])
  end

  it "uses Eastern calendar boundaries across the spring daylight-saving transition" do
    event(zone.local(2026, 3, 8) - 1.second, request: 1)
    event(zone.local(2026, 3, 8), request: 1)
    event(zone.local(2026, 3, 14, 23, 59, 59), request: 1)
    event(zone.local(2026, 3, 15), request: 1)

    periods = described_class.new("2026-03-15").periods

    expect(periods[0]).to include(start_date: Date.new(2026, 3, 8), end_date: Date.new(2026, 3, 14), requests: 2)
    expect(periods[1][:requests]).to eq(1)
  end

  it "uses Eastern calendar boundaries across the fall daylight-saving transition" do
    event(zone.local(2026, 11, 1) - 1.second, request: 1)
    event(zone.local(2026, 11, 1), request: 1)
    event(zone.local(2026, 11, 7, 23, 59, 59), request: 1)
    event(zone.local(2026, 11, 8), request: 1)

    periods = described_class.new("2026-11-08").periods

    expect(periods[0]).to include(start_date: Date.new(2026, 11, 1), end_date: Date.new(2026, 11, 7), requests: 2)
    expect(periods[1][:requests]).to eq(1)
  end

  it "selects completed weeks across a year boundary" do
    periods = described_class.new("2027-01-03").periods

    expect(periods.map { |period| [period[:start_date], period[:end_date]] }).to eq([
      [Date.new(2026, 12, 27), Date.new(2027, 1, 2)],
      [Date.new(2026, 12, 20), Date.new(2026, 12, 26)],
      [Date.new(2025, 12, 28), Date.new(2026, 1, 3)],
      [Date.new(2024, 12, 29), Date.new(2025, 1, 4)]
    ])
  end
end
