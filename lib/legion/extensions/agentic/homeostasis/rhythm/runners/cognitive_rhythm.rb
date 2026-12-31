# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Rhythm
          module Runners
            module CognitiveRhythm
              include Legion::Logging::Helper
              include Legion::Extensions::Agentic::Homeostasis::Rhythm::Helpers::Constants
              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              def add_cognitive_rhythm(name:, rhythm_type:, dimension:, period: nil,
                                       amplitude: 0.5, phase_offset: 0.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} custom_period=#{!period.nil?}")
                rhythm = engine.add_rhythm(
                  name:         name,
                  rhythm_type:  rhythm_type,
                  dimension:    dimension,
                  period:       period,
                  amplitude:    amplitude,
                  phase_offset: phase_offset
                )
                unless rhythm
                  log.warn("[rhythm] action=#{__method__} reason=limit_reached_or_invalid")
                  return { success: false, reason: :limit_reached_or_invalid }
                end

                reply = { success: true, rhythm_id: rhythm.id, name: rhythm.name, dimension: rhythm.dimension }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def remove_cognitive_rhythm(rhythm_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} operation=remove")
                result = engine.remove_rhythm(rhythm_id: rhythm_id)
                reply = result[:success] ? result : { success: false, reason: result[:reason] }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[rhythm] action=#{__method__} reason=#{reply[:reason]}") unless reply[:success]
                log.info("[rhythm] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def current_rhythm_state(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} source=rhythms")
                reply = { success: true, state: engine.current_state }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} dimensions=#{reply[:state].size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def dimension_rhythm_value(dimension:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} scope=dimension")
                value = engine.dimension_value(dimension: dimension)
                reply = { success: true, dimension: dimension, value: value.round(4) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} value=#{reply[:value]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def optimal_for_task(dimension:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} scope=dimension")
                reply = { success: true, dimension: dimension, optimal: engine.optimal_for(dimension: dimension) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} optimal=#{reply[:optimal]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def best_time_for_task(dimension:, within: 3600, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} window_seconds=#{within}")
                time = engine.best_time_for(dimension: dimension, within: within)
                unless time
                  log.debug("[rhythm] action=#{__method__} reason=no_rhythms_for_dimension")
                  return { success: false, reason: :no_rhythms_for_dimension }
                end

                reply = { success: true, dimension: dimension, best_time: time.iso8601, within_seconds: within }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} found=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def cognitive_rhythm_profile(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} source=rhythms")
                reply = { success: true, profile: engine.cognitive_profile }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} dimensions=#{reply[:profile].size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def peak_cognitive_dimensions(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} filter=peak")
                dims = engine.peak_dimensions
                reply = { success: true, dimensions: dims, count: dims.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} count=#{dims.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def trough_cognitive_dimensions(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} filter=trough")
                dims = engine.trough_dimensions
                reply = { success: true, dimensions: dims, count: dims.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} count=#{dims.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def cognitive_rhythm_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[rhythm] action=#{__method__} source=rhythms")
                reply = { success: true }.merge(engine.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[rhythm] action=#{__method__} rhythms=#{reply[:rhythm_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Homeostasis::Rhythm::Helpers::RhythmEngine.new
              end
            end
          end
        end
      end
    end
  end
end
