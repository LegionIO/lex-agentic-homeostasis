# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            # One validated policy per measured tick, including standalone runs
            # before the host has installed the extension's defaults.
            module RegulationPolicy
              class << self
                def current(**)
                  settings = Legion::Extensions::Agentic::Homeostasis.settings
                  raise ArgumentError, 'agentic.homeostasis must be a hash' unless settings.is_a?(Hash)

                  defaults = Legion::Extensions::Agentic::Homeostasis.default_settings[:regulation]
                  configured = settings.fetch(:regulation, {})
                  raise ArgumentError, 'regulation must be a hash' unless configured.is_a?(Hash)

                  policy = Legion::Settings::DeepMerge.merge_defaults(defaults: defaults, settings: configured)
                  validate_structure!(policy, defaults)
                  validate_limits!(policy, defaults)
                  policy.freeze
                end

                private

                def validate_structure!(values, defaults)
                  unless values.is_a?(Hash) && values.size == defaults.size && defaults.each_key.all? { |key| values.key?(key) }
                    raise ArgumentError, 'invalid regulation settings'
                  end

                  defaults.each do |key, value|
                    next unless value.is_a?(Hash)

                    validate_structure!(values[key], value)
                    values[key].freeze
                  end
                end

                def validate_limits!(policy, defaults)
                  policy[:setpoints].each_value do |point|
                    fraction!(point, :target)
                    fraction!(point, :tolerance)
                    raise ArgumentError, 'regulation tolerance must be positive' unless point[:tolerance].positive?
                  end
                  policy[:gains].each_key { |name| fraction!(policy[:gains], name) }
                  %i[deadband_ratio signal_threshold adaptation_alpha].each { |name| fraction!(policy, name) }
                  number!(policy, :max_dampen, defaults[:max_dampen]..0.0)
                  number!(policy, :max_amplify, 0.0..defaults[:max_amplify])
                  number!(policy, :max_deviation, 0.0..defaults[:max_deviation])
                  raise ArgumentError, 'regulation max_deviation must be positive' unless policy[:max_deviation].positive?

                  history_limit!(policy, defaults)
                  ordered!(policy[:health], %i[dysregulated strained compensating stable])
                  load = policy[:allostatic]
                  history_limit!(load, defaults[:allostatic])
                  ordered!(load, %i[healthy elevated critical])
                  fraction!(load, :decay_rate)
                  fraction!(load, :accumulation)
                end

                def history_limit!(values, defaults)
                  count = values[:history_limit]
                  return if count.is_a?(Integer) && count.between?(1, defaults[:history_limit])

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
