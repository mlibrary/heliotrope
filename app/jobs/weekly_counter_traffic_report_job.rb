# frozen_string_literal: true

class WeeklyCounterTrafficReportJob < ApplicationJob
  queue_as :default

  def perform(report_date)
    periods = WeeklyCounterTrafficReportService::Report.new(report_date).periods
    WeeklyCounterTrafficReportMailer.report(periods).deliver_now
    Rails.logger.info("[WeeklyCounterTrafficReportJob] emailed report for #{periods.first[:start_date]} to #{periods.first[:end_date]}")
  end
end
