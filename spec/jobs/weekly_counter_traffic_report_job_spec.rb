# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WeeklyCounterTrafficReportJob, type: :job do
  it "emails both formats with the selected period and counts" do
    CounterReport.create!(press: 1, access_type: "Controlled", request: 1, institution: 0,
                          created_at: ActiveSupport::TimeZone["America/Detroit"].local(2026, 12, 6))

    expect { described_class.perform_now("2026-12-13") }.to change { ActionMailer::Base.deliveries.size }.by(1)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq(["fulcrum-dev@umich.edu"])
    expect(mail.subject).to include("2026-12-06", "2026-12-12")
    [mail.text_part, mail.html_part].each do |part|
      expect(part.body.decoded).to include("Last week", "2026-12-06", "2025-12-07", "Institution 0")
      expect(part.body.decoded).to include("purged")
    end
    expect(mail.text_part.body.decoded).to include("Requests: 1", "Institution 0 requests: 1")
  end
end
