# frozen_string_literal: true

# Production cron: CRON_TZ=America/Detroit, then at 1 a.m. on Sundays:
# 0 1 * * 0 cd /path/to/heliotrope && RAILS_ENV=production bundle exec rails heliotrope:weekly_counter_traffic_report
namespace :heliotrope do
  desc "Email the weekly COUNTER traffic report"
  task weekly_counter_traffic_report: :environment do
    report_date = Time.current.in_time_zone(WeeklyCounterTrafficReportService::Report::TIME_ZONE).to_date.iso8601
    WeeklyCounterTrafficReportJob.perform_later(report_date)
  end
end
