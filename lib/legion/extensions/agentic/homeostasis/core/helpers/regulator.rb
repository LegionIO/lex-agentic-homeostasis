# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/core/helpers/constants'
require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulation_validation'
require 'legion/extensions/agentic/homeostasis/core/helpers/setpoint'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            class Regulator
              attr_reader :setpoints, :signals, :regulation_count, :health_label

              def initialize(**)
                settings = Legion::Extensions::Agentic::Homeostasis.settings
                raise ArgumentError, 'agentic.homeostasis must be a hash' unless settings.is_a?(Hash)

                regulation = settings[:regulation]
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationValidation.validate!(regulation: regulation)
                @setpoints = build_setpoints(setpoints: regulation[:setpoints])
                @health_label = :stable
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

                  error = sp.update(value, history_limit: regulation[:history_limit], max_deviation: regulation[:max_deviation])
                  gain = regulation[:gains][subsystem]
                  signal = compute_signal(error: error, tolerance: sp.tolerance, gain: gain, regulation: regulation)

                  new_signals[subsystem] = {
                    type:             classify_signal(signal: signal, threshold: regulation[:signal_threshold]),
                    magnitude:        signal.abs,
                    direction:        signal,
                    error:            error,
                    within_tolerance: sp.within_tolerance?
                  }
                end

                @health_label = classify_health(levels: regulation[:health])
                @signals = new_signals
              end

              def regulation_health
                return 1.0 if @setpoints.empty?

                in_tolerance = @setpoints.values.count(&:within_tolerance?)
                in_tolerance.to_f / @setpoints.size
              end

              def worst_deviation
                worst = @setpoints.values.max_by(&:deviation_ratio)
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

              def compute_signal(error:, tolerance:, gain:, regulation:)
                return 0.0 if error.abs <= tolerance * regulation[:deadband_ratio]

                correction = -error * gain
                correction.clamp(regulation[:max_dampen], regulation[:max_amplify])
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
