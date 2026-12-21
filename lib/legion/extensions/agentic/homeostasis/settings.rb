# frozen_string_literal: true

require 'legion/settings'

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
            variables:   { setpoint: 0.5, tolerance: 0.15, correction_rate: 0.08, drift_rate: 0.02 },
            idle_budget: V1_IDLE_BUDGET.merge(backoff_seconds: V1_IDLE_BUDGET[:backoff_seconds].dup),
            regulation:  {
              setpoints: {
                emotional_arousal:   { target: 0.4, tolerance: 0.2 },
                curiosity_intensity: { target: 0.5, tolerance: 0.25 },
                cognitive_load:      { target: 0.6, tolerance: 0.2 },
                memory_health:       { target: 0.7, tolerance: 0.15 },
                prediction_accuracy: { target: 0.6, tolerance: 0.2 },
                trust_stability:     { target: 0.7, tolerance: 0.15 },
                attention_breadth:   { target: 0.5, tolerance: 0.2 }
              },
              gains: {
                emotional_arousal:   0.3,
                curiosity_intensity: 0.2,
                cognitive_load:      0.4,
                memory_health:       0.1,
                prediction_accuracy: 0.15,
                trust_stability:     0.1,
                attention_breadth:   0.2
              },
              deadband_ratio: 0.1, signal_threshold: 0.01, max_deviation: 3.0,
              adaptation_alpha: 0.05, max_dampen: -0.5, max_amplify: 0.5, history_limit: 100,
              health: { stable: 0.8, compensating: 0.6, strained: 0.4, dysregulated: 0.2 },
              allostatic: {
                healthy: 0.3, elevated: 0.6, critical: 0.85,
                decay_rate: 0.02, accumulation: 0.05, history_limit: 200
              }
            }
          }
        end
      end
    end
  end
end

# GAIA can require the budget or regulator before host discovery.
Legion::Settings.get.load_module_settings(
  extensions: { agentic: { homeostasis: Legion::Extensions::Agentic::Homeostasis.default_settings } }
)
