# frozen_string_literal: true

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          module Helpers
            module Constants
              BALANCE_LABELS = %i[optimal stable normal strained critical].freeze
              DEVIATION_LABELS = %i[extreme major moderate minor negligible].freeze

              VARIABLE_CATEGORIES = %i[
                general arousal attention cognitive_load emotional_valence
                confidence curiosity fatigue motivation
                social_engagement uncertainty
              ].freeze
            end
          end
        end
      end
    end
  end
end
