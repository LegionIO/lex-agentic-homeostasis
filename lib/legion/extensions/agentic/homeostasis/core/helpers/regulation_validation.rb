# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/core/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            # Validate the complete tick before changing any learned state.
            module RegulationValidation
              class << self
                def validate!(regulation:, **)
                  keys!(regulation, %i[setpoints gains deadband_ratio signal_threshold max_deviation adaptation_alpha
                                       max_dampen max_amplify history_limit health allostatic])
                  subsystems = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SUBSYSTEM_NAMES
                  keys!(regulation[:setpoints], subsystems)
                  keys!(regulation[:gains], subsystems)
                  subsystems.each do |name|
                    point = regulation[:setpoints][name]
                    keys!(point, %i[target tolerance])
                    fraction!(point, :target)
                    fraction!(point, :tolerance)
                    raise ArgumentError, 'regulation tolerance must be positive' unless point[:tolerance].positive?

                    fraction!(regulation[:gains], name)
                  end

                  %i[deadband_ratio signal_threshold adaptation_alpha].each { |name| fraction!(regulation, name) }
                  number!(regulation, :max_dampen, -0.5..0.0)
                  number!(regulation, :max_amplify, 0.0..0.5)
                  number!(regulation, :max_deviation, 0.0..3.0)
                  raise ArgumentError, 'regulation max_deviation must be positive' unless regulation[:max_deviation].positive?

                  history_limit!(regulation, 100)
                  labels = %i[dysregulated strained compensating stable]
                  keys!(regulation[:health], labels)
                  ordered!(regulation[:health], labels)
                  validate_load!(load: regulation[:allostatic])
                end

                def validate_load!(load:, **)
                  keys!(load, %i[healthy elevated critical decay_rate accumulation history_limit])
                  history_limit!(load, 200)
                  ordered!(load, %i[healthy elevated critical])
                  fraction!(load, :decay_rate)
                  fraction!(load, :accumulation)
                end

                private

                def keys!(values, keys)
                  return if values.is_a?(Hash) && values.size == keys.size && keys.all? { |key| values.key?(key) }

                  raise ArgumentError, 'invalid regulation settings'
                end

                def history_limit!(values, maximum)
                  count = values[:history_limit]
                  return if count.is_a?(Integer) && count.between?(1, maximum)

                  raise ArgumentError, 'invalid regulation history_limit'
                end

                def ordered!(values, keys)
                  keys.each { |key| fraction!(values, key) }
                  return if values.values_at(*keys).each_cons(2).all? { |left, right| left < right }

                  raise ArgumentError, 'regulation thresholds must be strictly increasing'
                end

                def fraction!(values, key)
                  number!(values, key, 0.0..1.0)
                end

                def number!(values, key, range)
                  value = values[key]
                  return if (value.is_a?(Integer) || (value.is_a?(Float) && value.finite?)) && range.cover?(value)

                  raise ArgumentError, "regulation #{key} must be a finite number in #{range}"
                end
              end
            end
          end
        end
      end
    end
  end
end
