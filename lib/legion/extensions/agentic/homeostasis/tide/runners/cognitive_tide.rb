# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Tide
          module Runners
            module CognitiveTide
              include Legion::Logging::Helper
              extend self

              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def add_oscillator(oscillator_type: :primary, period: 86_400, amplitude: 1.0,
                                 phase_offset: 0.0, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng = engine || tide_engine
                osc = eng.add_oscillator(
                  oscillator_type: oscillator_type.to_sym,
                  period:          period,
                  amplitude:       amplitude,
                  phase_offset:    phase_offset
                )
                log.debug("[cognitive_tide] oscillator added: type=#{oscillator_type} " \
                          "period=#{period} amplitude=#{amplitude}")
                reply = { success: true, oscillator: osc.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def check_tide(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng   = engine || tide_engine
                level = eng.composite_tide_level
                phase = eng.current_phase
                label = Legion::Extensions::Agentic::Homeostasis::Tide::Helpers::Constants::TIDE_LABELS.find do |tl|
                  tl[:range].cover?(level)
                end&.fetch(:label, 'ebb')
                log.debug("[cognitive_tide] check_tide: level=#{level.round(3)} phase=#{phase} label=#{label}")
                reply = {
                  success: true,
                  level:   level,
                  phase:   phase,
                  label:   label
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} phase=#{phase} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def deposit_idea(domain:, idea:, capacity: 20, tide_threshold: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tide] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || tide_engine

                if tide_threshold
                  level = eng.composite_tide_level
                  if level > tide_threshold
                    log.debug("[cognitive_tide] deposit_idea skipped: tide=#{level.round(3)} above threshold=#{tide_threshold}")
                    log.debug("[tide] action=#{__method__} reason=tide_too_high")
                    return { success: false, reason: :tide_too_high, level: level }
                  end
                end

                deposited = eng.deposit_to_pool(domain: domain, item: idea, capacity: capacity)
                log.debug("[cognitive_tide] deposit_idea: domain=#{domain} deposited=#{deposited}")
                reply = { success: deposited, domain: domain }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[tide] action=#{__method__} reason=not_deposited") unless deposited
                log.info("[tide] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def harvest(min_depth: 0.0, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng    = engine || tide_engine
                result = eng.harvest_pools(min_depth: min_depth.to_f)
                total  = result.values.sum(&:size)
                log.debug("[cognitive_tide] harvest: domains=#{result.keys.size} total_items=#{total}")
                reply = { success: true, harvested: result, total_items: total }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} items=#{total} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def tide_forecast(duration: 86_400, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng      = engine || tide_engine
                forecast = eng.tide_forecast(duration)
                log.debug("[cognitive_tide] tide_forecast: duration=#{duration} steps=#{forecast.size}")
                reply = { success: true, forecast: forecast, duration: duration }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} steps=#{forecast.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def tide_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng    = engine || tide_engine
                report = eng.tide_report
                log.debug("[cognitive_tide] tide_status: level=#{report[:level].round(3)} " \
                          "phase=#{report[:phase]} pools=#{report[:pool_count]}")
                reply = report.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} phase=#{report[:phase]} pools=#{report[:pool_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :error, operation: __method__)
                { success: false, error: e.message }
              end

              def tide_maintenance(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                eng = engine || tide_engine
                eng.evaporate_all!
                eng.oscillators.each(&:tick!)
                pools_maintained = eng.pools.size
                phase            = eng.current_phase
                level            = eng.composite_tide_level
                log.debug("[tide] maintenance: pools=#{pools_maintained} phase=#{phase} level=#{level}")
                reply = { success: true, pools_maintained: pools_maintained, current_phase: phase, tide_level: level }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tide] action=#{__method__} pools=#{pools_maintained} phase=#{phase} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def tide_engine
                @tide_engine ||= Legion::Extensions::Agentic::Homeostasis::Tide::Helpers::TideEngine.new
              end
            end
          end
        end
      end
    end
  end
end
