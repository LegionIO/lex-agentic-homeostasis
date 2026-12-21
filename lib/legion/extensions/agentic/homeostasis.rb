# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/version'
require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/homeostasis'
require 'legion/extensions/agentic/homeostasis/fatigue_model'
require 'legion/extensions/agentic/homeostasis/metabolism'
require 'legion/extensions/agentic/homeostasis/rhythm'
require 'legion/extensions/agentic/homeostasis/tempo'
require 'legion/extensions/agentic/homeostasis/tide'
require 'legion/extensions/agentic/homeostasis/weathering'
require 'legion/extensions/agentic/homeostasis/weather'
require 'legion/extensions/agentic/homeostasis/pendulum'
require 'legion/extensions/agentic/homeostasis/cocoon'
require 'legion/extensions/agentic/homeostasis/fossil_fuel'
require 'legion/extensions/agentic/homeostasis/hourglass'
require 'legion/extensions/agentic/homeostasis/core'
require 'legion/extensions/agentic/homeostasis/neuromodulation'
require 'legion/extensions/agentic/homeostasis/neural_oscillation'
require 'legion/extensions/agentic/homeostasis/temporal'
require 'legion/extensions/agentic/homeostasis/temporal_discounting'
require 'legion/extensions/agentic/homeostasis/surplus'
require 'legion/extensions/agentic/homeostasis/tectonics'
require 'legion/extensions/agentic/homeostasis/furnace'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        extend Legion::Extensions::Core if Legion::Extensions.const_defined?(:Core, false)

        def self.transport_required? = false
        def self.skills_required? = false
        def self.remote_invocable? = false
        def self.mcp_tools? = false
        def self.mcp_tools_deferred? = false
        def self.sticky_tools? = false
      end
    end
  end
end
