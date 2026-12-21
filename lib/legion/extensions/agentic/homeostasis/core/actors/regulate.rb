# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Actor
            class Regulate < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis
              end

              def runner_function
                'regulate'
              end

              def time
                seconds = Legion::Extensions::Agentic::Homeostasis.settings[:timers][:regulate_seconds]
                return seconds if seconds.is_a?(Numeric) && seconds.real? && seconds.finite? && seconds.positive?

                raise ArgumentError, 'regulate_seconds must be positive and finite'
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
