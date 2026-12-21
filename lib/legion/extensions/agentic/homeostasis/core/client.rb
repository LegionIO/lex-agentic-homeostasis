# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/core/runners/homeostasis'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          class Client
            include Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis

            attr_reader :regulator, :allostatic_load

            def initialize(regulator: nil, allostatic_load: nil, **)
              @regulator = regulator || Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator.new
              @allostatic_load = allostatic_load || Legion::Extensions::Agentic::Homeostasis::Core::Helpers::AllostaticLoad.new
            end
          end
        end
      end
    end
  end
end
