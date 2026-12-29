class HeartbeatsController < ApplicationController
  railwatch_sample_details 0.0, only: :heartbeat

  # A device's check-in: the param picks what went wrong with it, if anything.
  def heartbeat
    Widget.count
    case params[:trouble]
    when "warning" then Rails.logger.warn("could not push")
    when "handled" then Rails.error.handle { raise "swallowed" }
    when "kept" then Railwatch.keep!
    when "refused" then return head :unprocessable_entity
    when "raised" then raise ArgumentError, "kaboom"
    end
    Rails.logger.info("checked in")
    render plain: "ok"
  end
end
