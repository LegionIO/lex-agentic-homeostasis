# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Tectonics
          module Actor
            class DriftTick < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Homeostasis::Tectonics::Runners::CognitiveTectonics
              end

              def runner_function
                'drift_tick'
              end

              def time
                timers = Legion::Extensions::Agentic::Homeostasis.settings[:timers]
                seconds = timers[:tectonics_drift_tick_seconds] if timers.is_a?(Hash)
                if seconds.is_a?(Numeric) && seconds.real? && seconds.finite? && seconds.positive?
                  log.debug("Timer function=#{runner_function} interval_seconds=#{seconds}")
                  return seconds
                end

                log.warn("Timer function=#{runner_function} reason=invalid_interval")
                raise ArgumentError, 'tectonics_drift_tick_seconds must be positive and finite'
              end

              def run_now?
                false
              end

              def use_runner?
                false
              end

              def check_subtask?
                false
              end

              def generate_task?
                false
              end
            end
          end
        end
      end
    end
  end
end
