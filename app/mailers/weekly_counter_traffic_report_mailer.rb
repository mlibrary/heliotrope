# frozen_string_literal: true

class WeeklyCounterTrafficReportMailer < ApplicationMailer
  default to: "fulcrum-dev@umich.edu"

  def report(periods)
    @periods = periods
    current = periods.first
    mail(subject: "Weekly COUNTER traffic: #{current[:start_date]} to #{current[:end_date]}")
  end
end
