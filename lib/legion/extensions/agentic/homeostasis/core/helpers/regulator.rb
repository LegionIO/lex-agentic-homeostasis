# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/core/helpers/constants'
require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulation_validation'
require 'legion/extensions/agentic/homeostasis/core/helpers/setpoint'
require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            class Regulator
              extend Legion::Logging::Helper

              attr_reader :setpoints, :signals, :regulation_count, :health_label, :measured_setpoints

              def self.load_fraction(elapsed:, budget:, **)
                return unless [elapsed, budget].all? { |number| number.is_a?(Numeric) && number.real? && number.finite? }
                return if elapsed.negative? || !budget.positive?

                elapsed >= budget ? 1.0 : elapsed.fdiv(budget)
              end

              # Use the final measurement even when the tick exceeded budget
              # before regulation could run. Only that tick's optional work
              # is deferred. The next decision needs fresh timing evidence.
              def self.defer_preparation?(tick_result:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                unless tick_result.is_a?(Hash) && tick_result[:success] == true
                  log.debug('Preparation pressure unavailable reason=incomplete_tick')
                  return false
                end

                load = load_fraction(elapsed: tick_result[:elapsed], budget: tick_result[:budget])
                unless load
                  log.debug('Preparation pressure unavailable reason=missing_measurement')
                  return false
                end

                regulation = Legion::Extensions::Agentic::Homeostasis.settings[:regulation]
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationValidation.validate!(regulation: regulation)
                limits = regulation[:setpoints][:cognitive_load]
                log.debug("Preparation pressure load=#{load} target=#{limits[:target]} tolerance=#{limits[:tolerance]}")
                defer = load > limits[:target] + limits[:tolerance] &&
                        correction(error: load - limits[:target], tolerance: limits[:tolerance],
                                   gain: regulation[:gains][:cognitive_load], regulation: regulation) < -regulation[:signal_threshold]
                elapsed = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("Preparation evaluated deferred=#{defer} duration_ms=#{elapsed.round(3)}")
                defer
              end

              def self.correction(error:, tolerance:, gain:, regulation:, **)
                return 0.0 if error.abs <= tolerance * regulation[:deadband_ratio]

                (-error * gain).clamp(regulation[:max_dampen], regulation[:max_amplify])
              end

              def initialize(**)
                settings = Legion::Extensions::Agentic::Homeostasis.settings
                raise ArgumentError, 'agentic.homeostasis must be a hash' unless settings.is_a?(Hash)

                regulation = settings[:regulation]
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationValidation.validate!(regulation: regulation)
                @setpoints = build_setpoints(setpoints: regulation[:setpoints])
                @measured_setpoints = {}.freeze
                @health_label = :unknown
                @signals = {}
                @regulation_count = 0
              end

              def regulate(observations)
                settings = Legion::Extensions::Agentic::Homeostasis.settings
                raise ArgumentError, 'agentic.homeostasis must be a hash' unless settings.is_a?(Hash)

                regulation = settings[:regulation]
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationValidation.validate!(regulation: regulation)
                @setpoints.each do |name, point|
                  config = regulation[:setpoints][name]
                  point.retune!(target: config[:target], tolerance: config[:tolerance], max_deviation: regulation[:max_deviation])
                end
                @regulation_count += 1
                new_signals = {}

                observations.each do |subsystem, value|
                  sp = @setpoints[subsystem]
                  next unless sp

                  error = sp.update(observed_value: value)
                  gain = regulation[:gains][subsystem]
                  signal = self.class.correction(error: error, tolerance: sp.tolerance, gain: gain, regulation: regulation)

                  new_signals[subsystem] = {
                    type:             classify_signal(signal: signal, threshold: regulation[:signal_threshold]),
                    magnitude:        signal.abs,
                    direction:        signal,
                    error:            error,
                    within_tolerance: sp.within_tolerance?
                  }
                end

                @measured_setpoints = @setpoints.select { |name, _point| new_signals.key?(name) }.freeze
                @health_label = classify_health(levels: regulation[:health])
                @signals = new_signals
              end

              def regulation_health
                return if @measured_setpoints.empty?

                in_tolerance = @measured_setpoints.values.count(&:within_tolerance?)
                in_tolerance.fdiv(@measured_setpoints.size)
              end

              def worst_deviation
                worst = @measured_setpoints.values.max_by(&:deviation_ratio)
                return nil unless worst

                { subsystem: worst.name, deviation_ratio: worst.deviation_ratio, error: worst.error }
              end

              def subsystem_status(subsystem)
                sp = @setpoints[subsystem]
                return nil unless sp

                signal = @signals[subsystem]
                sp.to_h.merge(signal: signal)
              end

              def adapt_setpoints(**)
                alpha = Legion::Extensions::Agentic::Homeostasis.settings[:regulation][:adaptation_alpha]
                @signals.each_key do |name|
                  sp = @setpoints[name]
                  sp.adapt_target(alpha: alpha) if sp.within_tolerance?
                end
              end

              def to_h
                {
                  setpoints:        @setpoints.transform_values(&:to_h),
                  signals:          @signals,
                  regulation_count: @regulation_count,
                  health:           regulation_health,
                  health_label:     health_label
                }
              end

              private

              def classify_health(levels:)
                health = regulation_health
                return :unknown unless health

                return :stable if health >= levels[:stable]
                return :compensating if health >= levels[:compensating]
                return :strained if health >= levels[:strained]
                return :dysregulated if health >= levels[:dysregulated]

                :critical
              end

              def build_setpoints(setpoints:)
                # Preserve the subsystem tie order even when only one key is overridden.
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SUBSYSTEM_NAMES.to_h do |name|
                  config = setpoints[name]
                  point = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Setpoint.new(
                    name: name, target: config[:target], tolerance: config[:tolerance]
                  )
                  [name, point]
                end
              end

              def classify_signal(signal:, threshold:)
                if signal < -threshold
                  :dampen
                elsif signal > threshold
                  :amplify
                else
                  :hold
                end
              end
            end
          end
        end
      end
    end
  end
end
