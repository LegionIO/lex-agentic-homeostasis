# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module FatigueModel
          module Actor
            class Update < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Homeostasis::FatigueModel::Runners::CognitiveFatigueModel
              end

              def runner_function
                'update_cognitive_fatigue_model'
              end

              def time
                timers = Legion::Extensions::Agentic::Homeostasis.settings[:timers]
                seconds = timers[:fatigue_model_update_seconds] if timers.is_a?(Hash)
                if seconds.is_a?(Numeric) && seconds.real? && seconds.finite? && seconds.positive?
                  log.debug("Timer function=#{runner_function} interval_seconds=#{seconds}")
                  return seconds
                end

                log.warn("Timer function=#{runner_function} reason=invalid_interval")
                raise ArgumentError, 'fatigue_model_update_seconds must be positive and finite'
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
