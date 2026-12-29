# frozen_string_literal: true

module Railwatch
  # Adds `railwatch_sample` to controllers (route-level sampling, like
  # Nightwatch's Sample middleware) and captures the Inertia component name
  # when the app renders through inertia_rails.
  module ControllerHelpers
    extend ActiveSupport::Concern

    class_methods do
      # railwatch_sample 0.1, only: :index
      def railwatch_sample(rate, **options)
        before_action(**options) { Railwatch.sample(rate) }
      end

      # railwatch_sample_details 0.05, only: :heartbeat
      #
      # Every request is still recorded; its queries, cache events and the
      # rest are for `rate` of the routine ones. Decided after the action, so
      # a refusal (a halted callback, any status but 2xx) keeps its details.
      def railwatch_sample_details(rate, **options)
        after_action(**options) { Railwatch.sample_details(rate) if response.successful? }
      end

      def railwatch_never_sample(**options)
        before_action(**options) { Railwatch.dont_sample }
      end
    end
  end
end
