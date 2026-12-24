# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module NeuralOscillation
          module Actor
            class Tick < Legion::Extensions::Actors::Every
              def time
                timers = Legion::Extensions::Agentic::Homeostasis.settings[:timers]
                seconds = timers[:neural_oscillation_tick_seconds] if timers.is_a?(Hash)
                if seconds.is_a?(Numeric) && seconds.real? && seconds.finite? && seconds.positive?
                  log.debug("Timer function=#{runner_function} interval_seconds=#{seconds}")
                  return seconds
                end

                log.warn("Timer function=#{runner_function} reason=invalid_interval")
                raise ArgumentError, 'neural_oscillation_tick_seconds must be positive and finite'
              end

              def use_runner?
                false
              end

              def runner_function
                :update_neural_oscillations
              end

              def runner_class
                Legion::Extensions::Agentic::Homeostasis::NeuralOscillation::Runners::NeuralOscillation
              end
            end
          end
        end
      end
    end
  end
end
