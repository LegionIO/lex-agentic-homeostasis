# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/core/helpers/constants'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulation_policy'
require 'legion/extensions/agentic/homeostasis/core/helpers/setpoint'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            class Regulator
              attr_reader :setpoints, :signals, :regulation_count, :policy

              def initialize
                @policy = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationPolicy.current
                @setpoints = build_setpoints
                @signals = {}
                @regulation_count = 0
              end

              def regulate(observations)
                current = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationPolicy.current
                unless current == @policy
                  @setpoints.each_value { |point| point.apply_policy!(policy: current) }
                  @policy = current
                end
                @regulation_count += 1
                new_signals = {}

                observations.each do |subsystem, value|
                  sp = @setpoints[subsystem]
                  next unless sp

                  error = sp.update(value)
                  gain = @policy[:gains].fetch(subsystem)
                  signal = compute_signal(error, sp.tolerance, gain)

                  new_signals[subsystem] = {
                    type:             classify_signal(signal),
                    magnitude:        signal.abs,
                    direction:        signal,
                    error:            error,
                    within_tolerance: sp.within_tolerance?
                  }
                end

                @signals = new_signals
                new_signals
              end

              def regulation_health
                return 1.0 if @setpoints.empty?

                in_tolerance = @setpoints.values.count(&:within_tolerance?)
                in_tolerance.to_f / @setpoints.size
              end

              def health_label
                health = regulation_health
                levels = @policy[:health]
                return :stable if health >= levels[:stable]
                return :compensating if health >= levels[:compensating]
                return :strained if health >= levels[:strained]
                return :dysregulated if health >= levels[:dysregulated]

                :critical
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

              def adapt_setpoints
                @setpoints.each_value do |sp|
                  sp.adapt_target if sp.within_tolerance?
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

              def build_setpoints
                # Preserve the subsystem tie order even when only one key is overridden.
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SUBSYSTEM_NAMES.to_h do |name|
                  config = @policy[:setpoints].fetch(name)
                  point = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Setpoint.new(
                    name: name, target: config[:target], tolerance: config[:tolerance]
                  )
                  point.apply_policy!(policy: @policy)
                  [name, point]
                end
              end

              def compute_signal(error, tolerance, gain)
                return 0.0 if error.abs <= tolerance * @policy[:deadband_ratio]

                correction = -error * gain
                correction.clamp(@policy[:max_dampen], @policy[:max_amplify])
              end

              def classify_signal(signal)
                if signal < -@policy[:signal_threshold]
                  :dampen
                elsif signal > @policy[:signal_threshold]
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
