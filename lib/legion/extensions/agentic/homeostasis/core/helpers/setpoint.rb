# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            class Setpoint
              attr_reader :name, :target, :tolerance, :current_value, :error, :history, :deviation_ratio

              def initialize(name:, target:, tolerance:, **)
                @name = name
                @configured_target = @target = target.to_f
                @tolerance = tolerance.to_f
                @current_value = @target
                @error = 0.0
                @deviation_ratio = 0.0
                @history = []
              end

              # A gain or tolerance edit must not erase the learned target.
              # An explicit target change replaces only this subsystem's baseline.
              def retune!(target:, tolerance:, max_deviation:, **)
                @tolerance = tolerance.to_f
                if @configured_target != target
                  @configured_target = @target = target.to_f
                  @current_value = @target if @history.empty?
                  @error = @current_value - @target
                end
                @deviation_ratio = deviation(maximum: max_deviation)
              end

              # The single positional observation is part of the 0.1.10 client API.
              def update(value = nil, observed_value: value, **)
                raise ArgumentError, 'observed_value is required' if observed_value.nil?

                regulation = Legion::Extensions::Agentic::Homeostasis.settings[:regulation]
                @current_value = observed_value.to_f
                @error = @current_value - @target
                @deviation_ratio = deviation(maximum: regulation[:max_deviation])
                @history << { value: @current_value, error: @error, at: Time.now.utc }
                @history = @history.last(regulation[:history_limit])
                @error
              end

              def within_tolerance?
                # A short tick has spare capacity. Only exceeding the
                # configured upper limit counts as cognitive overload.
                return @current_value <= @target + @tolerance if @name == :cognitive_load

                @error.abs <= @tolerance
              end

              def adapt_target(alpha: Legion::Extensions::Agentic::Homeostasis.settings[:regulation][:adaptation_alpha], **)
                # Tick and the scheduler must share the configured budget.
                return @target if @name == :cognitive_load

                @target += (alpha * @error)
                @target = @target.clamp(0.0, 1.0)
              end

              def trend(window: nil, **)
                trends = Legion::Extensions::Agentic::Homeostasis.settings[:trends]
                window = trends[:setpoint_window] if window.nil?
                recent = @history.last(window)
                return :insufficient_data if recent.size < [2, trends[:minimum_samples]].max

                values = recent.map { |h| h[:value] }
                slope = linear_slope(values)

                if slope > trends[:setpoint_threshold]
                  :rising
                elsif slope < -trends[:setpoint_threshold]
                  :falling
                else
                  :stable
                end
              end

              def to_h
                {
                  name:             @name,
                  target:           @target,
                  tolerance:        @tolerance,
                  current_value:    @current_value,
                  error:            @error,
                  within_tolerance: within_tolerance?,
                  deviation_ratio:  deviation_ratio,
                  trend:            trend,
                  history_size:     @history.size
                }
              end

              private

              def deviation(maximum:)
                return 0.0 if @tolerance.zero?
                return 0.0 if @name == :cognitive_load && @error.negative?

                (@error.abs / @tolerance).clamp(0.0, maximum)
              end

              def linear_slope(values)
                n = values.size
                return 0.0 if n < 2

                sum_x = n * (n - 1) / 2.0
                sum_y = values.sum
                sum_xy = values.each_with_index.sum { |y, x| x * y }
                sum_x2 = (0...n).sum { |x| x * x }

                denominator = (n * sum_x2) - (sum_x * sum_x)
                return 0.0 if denominator.zero?

                ((n * sum_xy) - (sum_x * sum_y)) / denominator
              end
            end
          end
        end
      end
    end
  end
end
