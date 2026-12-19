# frozen_string_literal: true

require 'legion/settings'
require 'legion/settings/deep_merge'
require 'legion/extensions/agentic/homeostasis/core/helpers/constants'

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
          {
            idle_budget: V1_IDLE_BUDGET.merge(backoff_seconds: V1_IDLE_BUDGET[:backoff_seconds].dup),
            regulation:  {
              setpoints: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SETPOINTS.transform_values(&:dup),
              gains: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::REGULATION_GAIN.dup,
              deadband_ratio: 0.1, signal_threshold: 0.01, max_deviation: 3.0,
              adaptation_alpha: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SETPOINT_ADAPTATION_ALPHA,
              max_dampen: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::MAX_DAMPEN,
              max_amplify: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::MAX_AMPLIFY,
              history_limit: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::MAX_REGULATION_HISTORY,
              health: { stable: 0.8, compensating: 0.6, strained: 0.4, dysregulated: 0.2 },
              allostatic: {
                healthy:       Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::ALLOSTATIC_LOAD_HEALTHY,
                elevated:      Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::ALLOSTATIC_LOAD_ELEVATED,
                critical:      Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::ALLOSTATIC_LOAD_CRITICAL,
                decay_rate:    Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::ALLOSTATIC_DECAY_RATE,
                accumulation:  Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::ALLOSTATIC_ACCUMULATION,
                history_limit: Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::MAX_ALLOSTATIC_HISTORY
              }
            }
          }
        end
      end
    end
  end
end
