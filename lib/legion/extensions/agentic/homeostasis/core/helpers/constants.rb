# frozen_string_literal: true

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            module Constants
              # Stable order for selecting among equally deviating subsystems.
              SUBSYSTEM_NAMES = %i[
                emotional_arousal curiosity_intensity cognitive_load memory_health
                prediction_accuracy trust_stability attention_breadth
              ].freeze
              SIGNAL_TYPES = %i[dampen amplify hold].freeze
            end
          end
        end
      end
    end
  end
end
