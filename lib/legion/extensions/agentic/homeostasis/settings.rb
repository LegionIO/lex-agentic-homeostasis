# frozen_string_literal: true

require 'legion/settings'
require 'legion/settings/deep_merge'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        extend Legion::Settings::Helper

        # Version 1 did not store its policy. Its decoding rules must stay fixed
        # even when an operator changes the defaults for future reservations.
        V1_IDLE_BUDGET = {
          capacity: 6, window_seconds: 300, lease_seconds: 120,
          max_failures: 7, max_backoff_seconds: 900,
          backoff_seconds: { busy: 15, timeout: 30, provider_missing: 120, invalid_response: 60, error: 30 }.freeze
        }.freeze

        def self.default_settings(**)
          { idle_budget: V1_IDLE_BUDGET.merge(backoff_seconds: V1_IDLE_BUDGET[:backoff_seconds].dup) }
        end
      end
    end
  end
end
