# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/homeostasis/core/helpers/constants'
require 'legion/extensions/agentic/homeostasis/core/helpers/setpoint'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulator'
require 'legion/extensions/agentic/homeostasis/core/helpers/allostatic_load'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Runners
            module Homeostasis
              include Legion::Logging::Helper

              # Standalone runner hosts do not load the optional LegionIO host.
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def regulate(tick_results: {}, **)
                observations = extract_observations(tick_results)
                signals = {}
                unless observations.empty?
                  signals = regulator.regulate(observations)
                  allostatic_load.update(regulator)

                  # Adapt setpoints slowly when system is stable
                  regulator.adapt_setpoints if allostatic_load.classification == :healthy
                end

                log.debug("[homeostasis] regulated #{signals.size} subsystems, " \
                          "health=#{regulator.regulation_health.round(2)}, " \
                          "allostatic=#{allostatic_load.load.round(2)}")

                {
                  signals:              signals,
                  regulation_health:    regulator.regulation_health,
                  health_label:         regulator.health_label,
                  allostatic_load:      allostatic_load.load,
                  allostatic_class:     allostatic_load.classification,
                  subsystems_regulated: signals.size,
                  worst_deviation:      regulator.worst_deviation
                }
              end

              def modulation_for(subsystem:, **)
                sym = subsystem.to_sym
                signal = regulator.signals[sym]
                sp_status = regulator.subsystem_status(sym)

                log.debug("[homeostasis] modulation query: #{sym} -> #{signal&.dig(:type) || :unknown}")

                {
                  subsystem:       sym,
                  signal:          signal || { type: :hold, magnitude: 0.0, direction: 0.0 },
                  setpoint:        sp_status&.slice(:target, :tolerance, :current_value, :error, :within_tolerance),
                  allostatic_load: allostatic_load.load
                }
              end

              def allostatic_status(**)
                log.debug("[homeostasis] allostatic load=#{allostatic_load.load.round(2)} (#{allostatic_load.classification})")

                allostatic_load.to_h
              end

              def regulation_overview(**)
                {
                  health:           regulator.regulation_health,
                  health_label:     regulator.health_label,
                  allostatic_load:  allostatic_load.to_h,
                  setpoints:        regulator.setpoints.transform_values(&:to_h),
                  signals:          regulator.signals,
                  regulation_count: regulator.regulation_count
                }
              end

              def homeostasis_stats(**)
                {
                  regulation_count:     regulator.regulation_count,
                  regulation_health:    regulator.regulation_health,
                  health_label:         regulator.health_label,
                  allostatic_load:      allostatic_load.load,
                  allostatic_class:     allostatic_load.classification,
                  allostatic_peak:      allostatic_load.peak_load,
                  allostatic_trend:     allostatic_load.trend,
                  subsystems_tracked:   regulator.setpoints.size,
                  subsystems_deviating: regulator.setpoints.values.count { |element| !element.within_tolerance? },
                  worst_deviation:      regulator.worst_deviation
                }
              end

              private

              def regulator
                @regulator ||= Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator.new
              end

              def allostatic_load
                @allostatic_load ||= Legion::Extensions::Agentic::Homeostasis::Core::Helpers::AllostaticLoad.new
              end

              def extract_observations(tick_results)
                obs = {}

                obs[:emotional_arousal] = extract_arousal(tick_results)
                obs[:curiosity_intensity] = extract_curiosity(tick_results)
                obs[:cognitive_load] = extract_load(tick_results)
                obs[:memory_health] = extract_memory_health(tick_results)
                obs[:prediction_accuracy] = extract_prediction(tick_results)
                obs[:trust_stability] = extract_trust(tick_results)
                obs[:attention_breadth] = extract_attention(tick_results)

                obs.compact
              end

              def extract_arousal(tick_results)
                emotion = tick_results[:emotional_evaluation]
                return nil unless emotion.is_a?(Hash)

                emotion[:arousal] || emotion.dig(:momentum, :arousal) || emotion[:magnitude]
              end

              def extract_curiosity(tick_results)
                curiosity = tick_results[:working_memory_integration]
                return nil unless curiosity.is_a?(Hash)

                curiosity[:curiosity_intensity] || curiosity[:intensity]
              end

              def extract_load(tick_results)
                elapsed = tick_results[:elapsed]
                budget = tick_results[:budget]
                return unless measurement?(elapsed) && measurement?(budget) && budget.positive?

                (elapsed.to_f / budget).clamp(0.0, 1.0)
              end

              def measurement?(value)
                value.is_a?(Numeric) && value.real? && value.finite? && !value.negative?
              end

              def extract_memory_health(tick_results)
                memory = tick_results[:memory_consolidation]
                return nil unless memory.is_a?(Hash) && memory[:total].is_a?(Numeric) && memory[:total].positive?

                retained = (memory[:total] - (memory[:pruned] || 0)).to_f / memory[:total]
                retained.clamp(0.0, 1.0)
              end

              def extract_prediction(tick_results)
                prediction = tick_results[:prediction_engine]
                return unless measured_prediction?(prediction)

                accuracy = prediction[:accuracy].nil? ? prediction[:rolling_accuracy] : prediction[:accuracy]
                accuracy if measurement?(accuracy) && accuracy <= 1
              end

              def measured_prediction?(prediction)
                return false unless prediction.is_a?(Hash) && [nil, :completed, 'completed'].include?(prediction[:status])
                return false if prediction.values_at(:skip, :skipped, :error).any? || prediction.values_at(:meaningful, :success).include?(false)

                return prediction[:total_outcomes].is_a?(Integer) && prediction[:total_outcomes].positive? if prediction.key?(:total_outcomes)

                # An empty prediction store reports rolling accuracy 0.0 even
                # though no outcomes have been observed.
                prediction[:resolved] != [] || !prediction[:accuracy].nil?
              end

              def extract_trust(tick_results)
                reflection = tick_results[:post_tick_reflection]
                return nil unless reflection.is_a?(Hash)

                reflection[:cognitive_health]
              end

              def extract_attention(tick_results)
                attention = tick_results[:sensory_processing]
                return nil unless attention.is_a?(Hash)

                spotlight   = attention[:spotlight].to_f
                peripheral  = attention[:peripheral].to_f
                background  = attention[:background].to_f
                dropped     = attention[:dropped].to_f
                total       = spotlight + peripheral + background + dropped
                return nil unless total.positive?

                ((spotlight + peripheral) / total).clamp(0.0, 1.0)
              end
            end
          end
        end
      end
    end
  end
end
