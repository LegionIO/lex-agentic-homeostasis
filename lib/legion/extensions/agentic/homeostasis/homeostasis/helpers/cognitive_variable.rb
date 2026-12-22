# frozen_string_literal: true

require 'securerandom'

require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          module Helpers
            class CognitiveVariable
              attr_reader :id, :name, :category, :setpoint, :tolerance, :current_value,
                          :correction_count, :created_at
              attr_writer :correction_rate

              def initialize(name:, category: nil, setpoint: nil, tolerance: nil, correction_rate: nil, initial_value: nil, **)
                variables = Legion::Extensions::Agentic::Homeostasis.settings[:variables]
                category = variables[:category] if category.nil?
                setpoint = variables[:setpoint] if setpoint.nil?
                tolerance = variables[:tolerance] if tolerance.nil?
                correction_rate = variables[:correction_rate] if correction_rate.nil?

                validate_correction_bounds!(minimum: variables[:min_correction], maximum: variables[:max_correction])
                @id               = SecureRandom.uuid
                @name             = name
                @category         = category.to_sym
                @setpoint         = setpoint.to_f.clamp(0.0, 1.0)
                @tolerance        = tolerance.to_f.clamp(0.0, 0.5)
                @correction_rate  = correction_rate.to_f
                @current_value    = (initial_value || @setpoint).to_f.clamp(0.0, 1.0)
                @correction_count = 0
                @created_at       = Time.now.utc
              end

              def deviation
                (@current_value - @setpoint).abs.round(10)
              end

              def deviation_label(**)
                thresholds = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:deviation_thresholds]
                labels = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::DEVIATION_LABELS
                distance = deviation
                labels.find { |label| label == labels.last || distance >= thresholds[label] }
              end

              def in_range?
                deviation <= @tolerance
              end

              def balance_score(**)
                variables = Legion::Extensions::Agentic::Homeostasis.settings[:variables]
                span = [variables[:min_balance_span], @tolerance * variables[:balance_tolerance_multiplier]].max
                raise ArgumentError, 'balance span must be positive' unless span.positive? && span.finite?

                [1.0 - (deviation / span), 0.0].max.round(10)
              end

              def self.balance_label(score:, **)
                thresholds = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:balance_thresholds]
                labels = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::BALANCE_LABELS
                labels.find { |label| label == labels.last || score >= thresholds[label] }
              end

              def balance_label(**)
                self.class.balance_label(score: balance_score)
              end

              # Keep the requested rate so temporary limits do not rewrite a variable.
              def correction_rate(**)
                variables = Legion::Extensions::Agentic::Homeostasis.settings[:variables]
                minimum = variables[:min_correction]
                maximum = variables[:max_correction]
                validate_correction_bounds!(minimum: minimum, maximum: maximum)
                return 0.0 if maximum.zero? || @correction_rate.zero?

                @correction_rate.clamp(minimum, maximum)
              end

              def perturb!(amount:)
                @current_value = (@current_value + amount).clamp(0.0, 1.0).round(10)
                self
              end

              def correct!(**)
                return self if in_range?

                step = [deviation, correction_rate].min
                return self if step.zero?

                direction = @current_value > @setpoint ? -1 : 1
                @current_value = (@current_value + (direction * step)).clamp(0.0, 1.0).round(10)
                @correction_count += 1
                self
              end

              def drift!(rate: Legion::Extensions::Agentic::Homeostasis.settings[:variables][:drift_rate], **)
                direction = rand > 0.5 ? 1 : -1
                @current_value = (@current_value + (direction * rate)).clamp(0.0, 1.0).round(10)
                self
              end

              def reset!
                @current_value = @setpoint
                self
              end

              def to_h
                {
                  id:               @id,
                  name:             @name,
                  category:         @category,
                  setpoint:         @setpoint,
                  tolerance:        @tolerance,
                  current_value:    @current_value,
                  deviation:        deviation,
                  deviation_label:  deviation_label,
                  in_range:         in_range?,
                  balance_score:    balance_score,
                  balance_label:    balance_label,
                  correction_count: @correction_count,
                  correction_rate:  correction_rate,
                  created_at:       @created_at
                }
              end

              private

              def validate_correction_bounds!(minimum:, maximum:)
                valid = [minimum, maximum].all? { |limit| limit.is_a?(Numeric) && limit.real? && limit.between?(0, 1) }
                return if valid && (maximum.zero? || minimum <= maximum)

                raise ArgumentError, 'invalid correction bounds'
              end
            end
          end
        end
      end
    end
  end
end
