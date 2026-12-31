# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Pendulum
          module Runners
            module CognitivePendulum
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def create_pendulum(pole_pair:, amplitude: 0.5, period: 10.0,
                                  damping: Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::Constants::DAMPING_RATE, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                unless Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::Constants.valid_pole_pair?(pole_pair)
                  log.warn("[pendulum] action=#{__method__} reason=invalid_pole_pair")
                  return { success: false, error: :invalid_pole_pair, valid_pairs: Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::Constants::POLE_PAIRS.keys }
                end

                raise ArgumentError, 'amplitude must be 0.0..1.0' unless amplitude.between?(0.0, 1.0)
                raise ArgumentError, 'period must be positive' unless period.positive?

                if pendulum_engine.count >= Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::Constants::MAX_PENDULUMS
                  log.warn("[pendulum] action=#{__method__} reason=max_pendulums_reached")
                  return { success: false, error: :max_pendulums_reached, max: Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::Constants::MAX_PENDULUMS }
                end

                pendulum = pendulum_engine.create_pendulum(
                  pole_pair: pole_pair,
                  amplitude: amplitude,
                  period:    period,
                  damping:   damping
                )

                log.debug("[cognitive_pendulum] created pole_pair=#{pole_pair} id=#{pendulum.id[0..7]}")
                reply = { success: true, pendulum_id: pendulum.id, pole_pair: pole_pair, amplitude: pendulum.amplitude }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def swing(pendulum_id:, force: 0.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = pendulum_engine.swing(pendulum_id, force: force)
                unless result
                  log.debug("[cognitive_pendulum] swing failed: #{pendulum_id[0..7]} not found")
                  log.warn("[pendulum] action=#{__method__} reason=not_found")
                  return { success: false, error: :not_found }
                end

                log.debug("[cognitive_pendulum] swing id=#{pendulum_id[0..7]} position=#{result.current_position.round(4)}")
                reply = { success: true, pendulum_id: pendulum_id, current_position: result.current_position, dominant_pole: result.dominant_pole }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} position=#{reply[:current_position]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def damp_all(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                pendulum_engine.damp_all!
                count = pendulum_engine.count
                log.debug("[cognitive_pendulum] damped all (#{count} pendulums)")
                reply = { success: true, damped: count }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} damped=#{count} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def check_resonance(frequency:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                unless frequency.to_f.positive?
                  log.warn("[pendulum] action=#{__method__} reason=invalid_frequency")
                  return { success: false, error: :invalid_frequency, message: 'frequency must be positive' }
                end

                resonant_ids = pendulum_engine.check_resonance(frequency.to_f)
                log.debug("[cognitive_pendulum] resonance check frequency=#{frequency} matches=#{resonant_ids.size}")
                reply = { success: true, frequency: frequency, resonant_pendulum_ids: resonant_ids, count: resonant_ids.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def get_dominant_pole(pendulum_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                pole = pendulum_engine.dominant_pole(pendulum_id)
                if pole.nil?
                  log.debug("[cognitive_pendulum] dominant_pole failed: #{pendulum_id[0..7]} not found")
                  log.warn("[pendulum] action=#{__method__} reason=not_found")
                  return { success: false, error: :not_found }
                end

                log.debug("[cognitive_pendulum] dominant_pole id=#{pendulum_id[0..7]} pole=#{pole}")
                reply = { success: true, pendulum_id: pendulum_id, dominant_pole: pole }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} found=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def most_active(limit: 5, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                pendulums = pendulum_engine.most_active(limit: limit)
                log.debug("[cognitive_pendulum] most_active limit=#{limit} found=#{pendulums.size}")
                reply = { success: true, pendulums: pendulums.map(&:to_h), count: pendulums.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def most_damped(limit: 5, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                pendulums = pendulum_engine.most_damped(limit: limit)
                log.debug("[cognitive_pendulum] most_damped limit=#{limit} found=#{pendulums.size}")
                reply = { success: true, pendulums: pendulums.map(&:to_h), count: pendulums.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def pendulum_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = pendulum_engine.pendulum_report
                log.debug("[cognitive_pendulum] report total=#{report[:total]}")
                reply = { success: true, report: report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[pendulum] action=#{__method__} total=#{report[:total]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              def get_pendulum(pendulum_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[pendulum] action=#{__method__} phase=start")
                p = pendulum_engine.get(pendulum_id)
                reply = p ? { success: true, pendulum: p.to_h } : { success: false, error: :not_found }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[pendulum] action=#{__method__} reason=not_found") unless p
                log.info("[pendulum] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: :argument_error, message: e.message }
              end

              private

              def pendulum_engine
                @pendulum_engine ||= Legion::Extensions::Agentic::Homeostasis::Pendulum::Helpers::PendulumEngine.new
              end
            end
          end
        end
      end
    end
  end
end
