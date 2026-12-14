# frozen_string_literal: true

module WeeklyCounterTrafficReportService
  class Report
    TIME_ZONE = "America/Detroit"

    def initialize(report_date)
      @report_date = Date.iso8601(report_date)
    end

    def periods
      last_week = @report_date - @report_date.wday - 7
      [
        period("Last week", last_week),
        period("Previous week", last_week - 7),
        period("Same week, one year ago", nearest_sunday(last_week.advance(years: -1))),
        period("Same week, two years ago", nearest_sunday(last_week.advance(years: -2)))
      ]
    end

    private

      def nearest_sunday(date)
        date.wday <= 3 ? date - date.wday : date + (7 - date.wday)
      end

      def period(label, start_date)
        zone = ActiveSupport::TimeZone[TIME_ZONE]
        end_date = start_date + 7
        start_time = zone.local(start_date.year, start_date.month, start_date.day)
        end_time = zone.local(end_date.year, end_date.month, end_date.day)
        counts = CounterReport.where(created_at: start_time...end_time).pick(
          Arel.sql("COUNT(CASE WHEN request = 1 THEN 1 END)"),
          Arel.sql("COUNT(CASE WHEN investigation = 1 AND request IS NULL THEN 1 END)"),
          Arel.sql("COUNT(CASE WHEN search = 1 THEN 1 END)"),
          Arel.sql("COUNT(CASE WHEN institution = 0 AND request = 1 THEN 1 END)")
        )

        {
          label: label, start_date: start_date, end_date: end_date - 1,
          requests: counts[0], investigations: counts[1], searches: counts[2], world_requests: counts[3]
        }
      end
  end
end
