# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/constants'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/cognitive_variable'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          module Helpers
            class HomeostasisEngine
              def initialize(**)
                @variables = {}
              end

              def create_variable(name:, category: nil, setpoint: nil, tolerance: nil, correction_rate: nil, initial_value: nil, **)
                variables = Legion::Extensions::Agentic::Homeostasis.settings[:variables]
                category = variables[:category] if category.nil?
                return unless category.is_a?(String) || category.is_a?(Symbol)
                return unless Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::VARIABLE_CATEGORIES.include?(category.to_sym)

                limit = variables[:max_variables]
                raise ArgumentError, 'max_variables must be a nonnegative integer' unless limit.is_a?(Integer) && !limit.negative?
                return if limit.zero?

                variable = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::CognitiveVariable.new(
                  name:            name,
                  category:        category,
                  setpoint:        setpoint,
                  tolerance:       tolerance,
                  correction_rate: correction_rate,
                  initial_value:   initial_value
                )
                prune_if_needed(limit: limit)
                @variables[variable.id] = variable
                variable
              end

              def perturb(variable_id:, amount:)
                variable = @variables[variable_id]
                return nil unless variable

                variable.perturb!(amount: amount)
              end

              def correct(variable_id:)
                variable = @variables[variable_id]
                return nil unless variable

                variable.correct!
              end

              def correct_all(**)
                @variables.values.count do |variable|
                  before = variable.correction_count
                  variable.correct!
                  variable.correction_count > before
                end
              end

              def drift_all(rate: nil, **)
                rate = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:drift_rate] if rate.nil?
                @variables.each_value { |v| v.drift!(rate: rate) }
                @variables.size
              end

              def reset_variable(variable_id:)
                variable = @variables[variable_id]
                return nil unless variable

                variable.reset!
              end

              def out_of_range_variables
                @variables.values.reject(&:in_range?)
              end

              def variables_by_category(category:)
                cat = category.to_sym
                @variables.values.select { |v| v.category == cat }
              end

              def most_deviated(limit: Legion::Extensions::Agentic::Homeostasis.settings[:variables][:report_limit], **)
                @variables.values.sort_by { |v| -v.deviation }.first(limit)
              end

              def overall_balance
                return 1.0 if @variables.empty?

                scores = @variables.values.map(&:balance_score)
                (scores.sum / scores.size).round(10)
              end

              def overall_balance_label(**)
                Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::CognitiveVariable.balance_label(score: overall_balance)
              end

              def stress_index
                return 0.0 if @variables.empty?

                deviations = @variables.values.map(&:deviation)
                (deviations.sum / deviations.size).round(10)
              end

              def homeostasis_report(**)
                limit = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:summary_limit]
                {
                  total_variables:       @variables.size,
                  in_range_count:        @variables.values.count(&:in_range?),
                  out_of_range_count:    out_of_range_variables.size,
                  overall_balance:       overall_balance,
                  overall_balance_label: overall_balance_label,
                  stress_index:          stress_index,
                  most_deviated:         most_deviated(limit: limit).map(&:to_h),
                  category_breakdown:    category_breakdown
                }
              end

              def to_h
                {
                  total_variables:       @variables.size,
                  overall_balance:       overall_balance,
                  overall_balance_label: overall_balance_label,
                  stress_index:          stress_index
                }
              end

              private

              def category_breakdown
                breakdown = {}
                @variables.values.group_by(&:category).each do |cat, vars|
                  scores = vars.map(&:balance_score)
                  breakdown[cat] = {
                    count:        vars.size,
                    avg_balance:  (scores.sum / scores.size).round(10),
                    out_of_range: vars.count { |v| !v.in_range? }
                  }
                end
                breakdown
              end

              def prune_if_needed(limit:)
                excess = @variables.size + 1 - limit
                return unless excess.positive?

                @variables.values.min_by(excess, &:balance_score).each { |variable| @variables.delete(variable.id) }
              end
            end
          end
        end
      end
    end
  end
end
