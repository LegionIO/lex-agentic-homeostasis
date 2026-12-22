# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/homeostasis/runners/cognitive_homeostasis'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          class Client
            include Legion::Extensions::Agentic::Homeostasis::Homeostasis::Runners::CognitiveHomeostasis

            public :engine
          end
        end
      end
    end
  end
end
