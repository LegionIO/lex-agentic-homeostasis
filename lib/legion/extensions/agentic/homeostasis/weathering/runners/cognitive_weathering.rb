# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Weathering
          module Runners
            module CognitiveWeathering
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def apply_stressor(description:, stressor_type: :cognitive_overload, intensity: 0.5,
                                 duration: 3600, domain: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                stressor = Legion::Extensions::Agentic::Homeostasis::Weathering::Helpers::Stressor.new(
                  description:   description,
                  stressor_type: stressor_type,
                  intensity:     intensity,
                  duration:      duration,
                  domain:        domain
                )

                result = weathering_engine.apply_stressor(stressor)
                log.debug("[cognitive_weathering] stressor applied: type=#{stressor_type} " \
                          "intensity=#{intensity} impact=#{stressor.cumulative_impact.round(4)} " \
                          "integrity=#{result[:integrity].round(4)} fragile=#{result[:fragile]}")
                reply = result.merge(success: true, stressor: stressor.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weathering] action=#{__method__} fragile=#{result[:fragile]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def recover(amount: 1.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = weathering_engine.recover!(amount)
                log.debug("[cognitive_weathering] recovery: amount=#{amount} integrity=#{result[:integrity].round(4)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weathering] action=#{__method__} integrity=#{result[:integrity]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def rest(amount: 1.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = weathering_engine.rest!(amount)
                log.debug("[cognitive_weathering] rest: amount=#{amount} integrity=#{result[:integrity].round(4)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weathering] action=#{__method__} integrity=#{result[:integrity]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def weathering_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = weathering_engine.weathering_report
                log.debug("[cognitive_weathering] report: integrity=#{report[:integrity_label]} " \
                          "capacity=#{report[:effective_capacity].round(4)} " \
                          "stressors=#{report[:stressor_count]}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weathering] action=#{__method__} stressors=#{report[:stressor_count]} integrity=#{report[:integrity_label]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                report.merge(success: true)
              end

              def integrity_status(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[weathering] action=#{__method__} source=weathering")
                engine = weathering_engine
                reply = {
                  success:            true,
                  integrity:          engine.integrity.round(10),
                  integrity_label:    Legion::Extensions::Agentic::Homeostasis::Weathering::Helpers::Constants.integrity_label(engine.integrity),
                  tempering_level:    engine.tempering_level.round(10),
                  weathering_label:   Legion::Extensions::Agentic::Homeostasis::Weathering::Helpers::Constants.weathering_label(engine.tempering_level),
                  effective_capacity: engine.effective_capacity,
                  fragile:            engine.fragile?,
                  breaking:           engine.breaking?
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[weathering] action=#{__method__} fragile=#{reply[:fragile]} breaking=#{reply[:breaking]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def weathering_engine
                @weathering_engine ||= Legion::Extensions::Agentic::Homeostasis::Weathering::Helpers::WeatheringEngine.new
              end
            end
          end
        end
      end
    end
  end
end
