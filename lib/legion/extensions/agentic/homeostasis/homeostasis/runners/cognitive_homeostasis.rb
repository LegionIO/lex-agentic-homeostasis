# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/constants'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/cognitive_variable'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/homeostasis_engine'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          module Runners
            module CognitiveHomeostasis
              extend self

              ENGINE_INIT_LOCK = Mutex.new.freeze
              private_constant :ENGINE_INIT_LOCK

              def create_cognitive_variable(name:, category: nil, setpoint: nil,
                                            tolerance: nil, correction_rate: nil,
                                            initial_value: nil, **)
                var = engine.create_variable(
                  name:            name,
                  category:        category,
                  setpoint:        setpoint,
                  tolerance:       tolerance,
                  correction_rate: correction_rate,
                  initial_value:   initial_value
                )
                unless var
                  disabled = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:max_variables].zero?
                  return { success: false, error: disabled ? 'variable capacity disabled' : 'unknown variable category' }
                end

                { success: true }.merge(var.to_h)
              end

              def perturb_variable(variable_id:, amount:, **)
                result = engine.perturb(variable_id: variable_id, amount: amount)
                return { success: false, error: 'variable not found' } unless result

                { success: true }.merge(result.to_h)
              end

              def correct_variable(variable_id:, **)
                result = engine.correct(variable_id: variable_id)
                return { success: false, error: 'variable not found' } unless result

                { success: true }.merge(result.to_h)
              end

              def correct_all_variables(**)
                corrected = engine.correct_all
                { success: true, corrected: corrected }
              end

              def drift_all_variables(rate: nil, **)
                count = engine.drift_all(rate: rate)
                { success: true, drifted: count }
              end

              def reset_variable(variable_id:, **)
                result = engine.reset_variable(variable_id: variable_id)
                return { success: false, error: 'variable not found' } unless result

                { success: true }.merge(result.to_h)
              end

              def out_of_range_report(**)
                vars = engine.out_of_range_variables
                { success: true, count: vars.size, variables: vars.map(&:to_h) }
              end

              def variables_by_category_report(category:, **)
                vars = engine.variables_by_category(category: category)
                { success: true, category: category.to_sym, count: vars.size, variables: vars.map(&:to_h) }
              end

              def most_deviated_report(limit: Legion::Extensions::Agentic::Homeostasis.settings[:variables][:report_limit], **)
                vars = engine.most_deviated(limit: limit)
                { success: true, limit: limit, variables: vars.map(&:to_h) }
              end

              def homeostasis_report(**)
                engine.homeostasis_report.merge(success: true)
              end

              def update_cognitive_homeostasis(**)
                corrected = engine.correct_all
                { success: true, corrected: corrected, stats: engine.to_h }
              end

              def cognitive_homeostasis_stats(**)
                engine.to_h.merge(success: true)
              end

              private

              def engine(**)
                @engine || ENGINE_INIT_LOCK.synchronize do
                  @engine ||= Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::HomeostasisEngine.new
                end
              end
            end
          end
        end
      end
    end
  end
end
