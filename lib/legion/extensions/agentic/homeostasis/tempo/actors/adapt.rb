# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Tempo
          module Actor
            class Adapt < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Homeostasis::Tempo::Runners::Tempo
              end

              def runner_function
                'run_tempo_adaptation'
              end

              def time
                timers = Legion::Extensions::Agentic::Homeostasis.settings[:timers]
                seconds = timers[:tempo_adapt_seconds] if timers.is_a?(Hash)
                if seconds.is_a?(Numeric) && seconds.real? && seconds.finite? && seconds.positive?
                  log.debug("Timer function=#{runner_function} interval_seconds=#{seconds}")
                  return seconds
                end

                log.warn("Timer function=#{runner_function} reason=invalid_interval")
                raise ArgumentError, 'tempo_adapt_seconds must be positive and finite'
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
