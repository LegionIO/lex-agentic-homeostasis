# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/version'
require 'legion/extensions/agentic/homeostasis/settings'
require_relative 'homeostasis/homeostasis'
require_relative 'homeostasis/fatigue_model'
require 'legion/extensions/agentic/homeostasis/metabolism'
require_relative 'homeostasis/rhythm'
require_relative 'homeostasis/tempo'
require_relative 'homeostasis/tide'
require_relative 'homeostasis/weathering'
require_relative 'homeostasis/weather'
require_relative 'homeostasis/pendulum'
require_relative 'homeostasis/cocoon'
require_relative 'homeostasis/fossil_fuel'
require_relative 'homeostasis/hourglass'
require_relative 'homeostasis/core'
require_relative 'homeostasis/neuromodulation'
require_relative 'homeostasis/neural_oscillation'
require_relative 'homeostasis/temporal'
require_relative 'homeostasis/temporal_discounting'
require_relative 'homeostasis/surplus'
require_relative 'homeostasis/tectonics'
require_relative 'homeostasis/furnace'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        extend Legion::Extensions::Core if Legion::Extensions.const_defined? :Core, false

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
