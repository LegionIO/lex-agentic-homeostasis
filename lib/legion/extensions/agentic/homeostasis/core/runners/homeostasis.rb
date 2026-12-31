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
              extend self

              # GAIA can call this runner before the host injects Lex.
              include Legion::Logging::Helper

              def regulate(tick_results: {}, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[core] action=#{__method__} tick_fields=#{tick_results.size}")
                observations = extract_observations(tick_results)
                signals = {}
                unless observations.empty?
                  signals = regulator.regulate(observations)
                  allostatic_load.update(regulator)

                  # Adapt setpoints slowly when system is stable
                  regulator.adapt_setpoints if allostatic_load.classification == :healthy
                end

                health = regulator.regulation_health unless signals.empty?
                log.debug("[homeostasis] regulated #{signals.size} subsystems, " \
                          "health=#{health&.round(2) || :unknown}, " \
                          "allostatic=#{allostatic_load.load.round(2)}")

                reply = {
                  success:                   true,
                  signals:                   signals,
                  regulation_health:         health,
                  previous_cognitive_health: prior_health(tick_results),
                  health_label:              signals.empty? ? :unknown : regulator.health_label,
                  allostatic_load:           allostatic_load.load,
                  allostatic_class:          allostatic_load.classification,
                  subsystems_regulated:      signals.size,
                  worst_deviation:           signals.empty? ? nil : regulator.worst_deviation
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[core] action=#{__method__} measured=#{signals.size} health=#{reply[:health_label]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def modulation_for(subsystem:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[core] action=#{__method__} source=measured_signals")
                sym = subsystem.to_sym
                signal = regulator.signals[sym]
                sp_status = regulator.subsystem_status(sym)

                log.debug("[homeostasis] modulation query: #{sym} -> #{signal&.dig(:type) || :unknown}")

                reply = {
                  success:         true,
                  subsystem:       sym,
                  signal:          signal || { type: :hold, magnitude: 0.0, direction: 0.0 },
                  setpoint:        sp_status&.slice(:target, :tolerance, :current_value, :error, :within_tolerance),
                  allostatic_load: allostatic_load.load
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[core] action=#{__method__} signal=#{reply[:signal][:type]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def allostatic_status(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] allostatic load=#{allostatic_load.load.round(2)} (#{allostatic_load.classification})")

                reply = allostatic_load.to_h.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[core] action=#{__method__} load=#{allostatic_load.classification} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def regulation_overview(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[core] action=#{__method__} source=setpoints")
                reply = {
                  success:          true,
                  health:           regulator.regulation_health,
                  health_label:     regulator.health_label,
                  allostatic_load:  allostatic_load.to_h,
                  setpoints:        regulator.setpoints.transform_values(&:to_h),
                  signals:          regulator.signals,
                  regulation_count: regulator.regulation_count
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[core] action=#{__method__} regulated=#{reply[:regulation_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def homeostasis_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[core] action=#{__method__} source=regulator")
                reply = {
                  success:              true,
                  regulation_count:     regulator.regulation_count,
                  regulation_health:    regulator.regulation_health,
                  health_label:         regulator.health_label,
                  allostatic_load:      allostatic_load.load,
                  allostatic_class:     allostatic_load.classification,
                  allostatic_peak:      allostatic_load.peak_load,
                  allostatic_trend:     allostatic_load.trend,
                  subsystems_tracked:   regulator.setpoints.size,
                  subsystems_measured:  regulator.signals.size,
                  subsystems_deviating: regulator.signals.values.count { |signal| !signal[:within_tolerance] },
                  worst_deviation:      regulator.worst_deviation
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[core] action=#{__method__} measured=#{reply[:subsystems_measured]} deviating=#{reply[:subsystems_deviating]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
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

                obs.select { |_subsystem, value| measurement?(value) && value <= 1 }
              end

              def measured_phase?(phase)
                return false unless phase.is_a?(Hash) && [nil, :completed, 'completed'].include?(phase[:status])

                phase.values_at(:skip, :skipped, :error, :deferred).none? && !phase.values_at(:meaningful, :success).include?(false)
              end

              def extract_arousal(tick_results)
                emotion = tick_results[:emotional_evaluation]
                return unless measured_phase?(emotion)

                momentum = emotion[:momentum]
                emotion[:arousal] || (momentum[:arousal] if momentum.is_a?(Hash)) || emotion[:magnitude]
              end

              def extract_curiosity(tick_results)
                curiosity = tick_results[:working_memory_integration]
                return unless measured_phase?(curiosity)

                curiosity[:curiosity_intensity] || curiosity[:intensity]
              end

              def extract_load(tick_results)
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator.load_fraction(
                  elapsed: tick_results[:elapsed], budget: tick_results[:budget]
                )
              end

              def measurement?(value)
                value.is_a?(Numeric) && value.real? && value.finite? && !value.negative?
              end

              def extract_memory_health(tick_results)
                memory = tick_results[:memory_consolidation]
                return unless measured_phase?(memory) && measurement?(memory[:total]) && memory[:total].positive?

                pruned = memory[:pruned]
                return unless measurement?(pruned) && pruned <= memory[:total]

                (memory[:total] - pruned).to_f / memory[:total]
              end

              def extract_prediction(tick_results)
                prediction = tick_results[:prediction_engine]
                return unless measured_prediction?(prediction)

                prediction[:accuracy].nil? ? prediction[:rolling_accuracy] : prediction[:accuracy]
              end

              def measured_prediction?(prediction)
                return false unless measured_phase?(prediction)

                return prediction[:total_outcomes].is_a?(Integer) && prediction[:total_outcomes].positive? if prediction.key?(:total_outcomes)

                # An empty prediction store reports rolling accuracy 0.0 even
                # though no outcomes have been observed.
                prediction[:resolved] != [] || !prediction[:accuracy].nil?
              end

              def prior_health(tick_results)
                health = tick_results[:previous_cognitive_health]
                health if measurement?(health) && health <= 1
              end

              def extract_trust(tick_results)
                social = tick_results[:social_cognition]
                return unless measured_phase?(social)

                drift = social[:trust_drift]
                return unless drift.is_a?(Numeric) && drift.real? && drift.finite? && drift.between?(-1, 1)

                1.0 - drift.abs
              end

              def extract_attention(tick_results)
                attention = tick_results[:sensory_processing]
                return unless measured_phase?(attention)

                counts = attention.values_at(:spotlight, :peripheral, :background, :dropped)
                return unless counts.compact.all? { |count| measurement?(count) }

                total = counts.compact.sum
                return unless total.positive?

                counts.first(2).compact.sum.to_f / total
              end
            end
          end
        end
      end
    end
  end
end
