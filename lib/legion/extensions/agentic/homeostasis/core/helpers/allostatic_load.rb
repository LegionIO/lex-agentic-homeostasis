# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulation_validation'
require 'legion/extensions/agentic/homeostasis/core/helpers/regulator'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Core
          module Helpers
            class AllostaticLoad
              attr_reader :load, :history, :peak_load, :classification

              def initialize(**)
                @classification = :healthy
                @load = 0.0
                @peak_load = 0.0
                @history = []
              end

              def update(regulator)
                load = Legion::Extensions::Agentic::Homeostasis.settings[:regulation][:allostatic]
                Legion::Extensions::Agentic::Homeostasis::Core::Helpers::RegulationValidation.validate_load!(load: load)
                # Standalone adapters can supply an already-measured set via
                # the original setpoints interface.
                points = if regulator.is_a?(Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Regulator)
                           regulator.measured_setpoints
                         else
                           regulator.setpoints
                         end
                return @load if points.empty?

                in_tolerance, deviating = points.values.partition(&:within_tolerance?)

                accumulation = deviating.sum { |sp| sp.deviation_ratio * load[:accumulation] }
                recovery = in_tolerance.size * load[:decay_rate]

                @load = (@load + accumulation - recovery).clamp(0.0, 1.0)
                @peak_load = [@peak_load, @load].max
                @classification = classify(levels: load)

                @history << { load: @load, deviating: deviating.size, at: Time.now.utc }
                @history = @history.last(load[:history_limit])

                @load
              end

              def recovering?(**)
                trends = Legion::Extensions::Agentic::Homeostasis.settings[:trends]
                recent = @history.last(trends[:recovery_window])
                return false if recent.size < [2, trends[:minimum_samples]].max

                recent.last[:load] < recent.first[:load]
              end

              def trend(window: nil, **)
                trends = Legion::Extensions::Agentic::Homeostasis.settings[:trends]
                window = trends[:load_window] if window.nil?
                recent = @history.last(window)
                return :insufficient_data if recent.size < [2, trends[:minimum_samples]].max

                loads = recent.map { |h| h[:load] }
                avg_first_half = loads[0...(loads.size / 2)].sum / (loads.size / 2).to_f
                avg_second_half = loads[(loads.size / 2)..].sum / (loads.size - (loads.size / 2)).to_f

                delta = avg_second_half - avg_first_half
                if delta > trends[:load_threshold]
                  :accumulating
                elsif delta < -trends[:load_threshold]
                  :recovering
                else
                  :stable
                end
              end

              def reset
                @classification = :healthy
                @load = 0.0
                @peak_load = 0.0
                @history.clear
              end

              def to_h
                {
                  load:           @load,
                  peak_load:      @peak_load,
                  classification: classification,
                  recovering:     recovering?,
                  trend:          trend,
                  history_size:   @history.size
                }
              end

              private

              def classify(levels:)
                if @load <= levels[:healthy]
                  :healthy
                elsif @load <= levels[:elevated]
                  :elevated
                elsif @load <= levels[:critical]
                  :high
                else
                  :critical
                end
              end
            end
          end
        end
      end
    end
  end
end
