# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Neuromodulation
          module Runners
            module Neuromodulation
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def boost_modulator(name:, amount:, reason: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                mod_name = name.to_sym
                unless Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::MODULATORS.include?(mod_name)
                  log.warn("[neuromodulation] action=#{__method__} reason=unknown_modulator")
                  return { success: false, error: "Unknown modulator: #{name}" }
                end

                new_level = neuromod_system.boost(mod_name, amount.to_f, reason: reason)
                log.debug("[neuromodulation] boost #{mod_name} by #{amount} -> #{new_level.round(4)}")
                reply = {
                  success:   true,
                  modulator: mod_name,
                  level:     new_level.round(4),
                  state:     neuromod_system.modulators[mod_name].state_label
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} state=#{reply[:state]} level=#{reply[:level]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def suppress_modulator(name:, amount:, reason: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                mod_name = name.to_sym
                unless Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::MODULATORS.include?(mod_name)
                  log.warn("[neuromodulation] action=#{__method__} reason=unknown_modulator")
                  return { success: false, error: "Unknown modulator: #{name}" }
                end

                new_level = neuromod_system.suppress(mod_name, amount.to_f, reason: reason)
                log.debug("[neuromodulation] suppress #{mod_name} by #{amount} -> #{new_level.round(4)}")
                reply = {
                  success:   true,
                  modulator: mod_name,
                  level:     new_level.round(4),
                  state:     neuromod_system.modulators[mod_name].state_label
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} state=#{reply[:state]} level=#{reply[:level]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def modulator_level(name:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neuromodulation] action=#{__method__} source=modulators")
                mod_name = name.to_sym
                unless Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::MODULATORS.include?(mod_name)
                  log.warn("[neuromodulation] action=#{__method__} reason=unknown_modulator")
                  return { success: false, error: "Unknown modulator: #{name}" }
                end

                level = neuromod_system.level(mod_name)
                reply = {
                  success:   true,
                  modulator: mod_name,
                  level:     level.round(4),
                  state:     neuromod_system.modulators[mod_name].state_label
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} state=#{reply[:state]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def all_modulator_levels(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                levels = neuromod_system.all_levels
                log.debug("[neuromodulation] all levels: #{levels.map { |k, v| "#{k}=#{v.round(3)}" }.join(' ')}")
                reply = { success: true, levels: levels.transform_values { |v| v.round(4) } }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} modulators=#{levels.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def cognitive_influence(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                influences = neuromod_system.composite_influences
                log.debug('[neuromodulation] cognitive influence snapshot')
                reply = { success: true, influences: influences }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} influences=#{influences.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def is_optimal(name:, **) # rubocop:disable Naming/PredicatePrefix
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neuromodulation] action=#{__method__} check=optimal_range")
                mod_name = name.to_sym
                unless Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::MODULATORS.include?(mod_name)
                  log.warn("[neuromodulation] action=#{__method__} reason=unknown_modulator")
                  return { success: false, error: "Unknown modulator: #{name}" }
                end

                optimal = neuromod_system.modulators[mod_name].optimal?
                reply = {
                  success:   true,
                  modulator: mod_name,
                  optimal:   optimal,
                  level:     neuromod_system.level(mod_name).round(4),
                  range:     Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::OPTIMAL_RANGES[mod_name].to_s
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} optimal=#{reply[:optimal]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def system_balance(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                score = neuromod_system.balance_score
                states = neuromod_system.modulators.transform_values(&:state_label)
                status = if score >= 1.0
                           :fully_balanced
                         elsif score >= 0.75
                           :mostly_balanced
                         elsif score >= 0.5
                           :partially_balanced
                         else
                           :imbalanced
                         end
                log.debug("[neuromodulation] system balance: #{score.round(2)} status=#{status}")
                reply = {
                  success: true,
                  score:   score.round(4),
                  status:  status,
                  states:  states
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} status=#{status} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def modulator_history(name:, limit: 20, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neuromodulation] action=#{__method__} limit=#{limit}")
                mod_name = name.to_sym
                unless Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::Constants::MODULATORS.include?(mod_name)
                  log.warn("[neuromodulation] action=#{__method__} reason=unknown_modulator")
                  return { success: false, error: "Unknown modulator: #{name}" }
                end

                events = neuromod_system.modulators[mod_name].events.last(limit.to_i)
                reply = {
                  success:   true,
                  modulator: mod_name,
                  events:    events,
                  count:     events.size
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def update_neuromodulation(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neuromodulation] action=#{__method__} operation=drift")
                neuromod_system.tick
                levels = neuromod_system.all_levels
                log.debug('[neuromodulation] drift tick completed')
                reply = {
                  success: true,
                  action:  :drift_tick,
                  levels:  levels.transform_values { |v| v.round(4) }
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} modulators=#{levels.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def neuromodulation_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[neuromodulation] action=#{__method__} source=modulators")
                reply = {
                  success: true,
                  system:  neuromod_system.to_h
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[neuromodulation] action=#{__method__} result=reported duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def neuromod_system
                @neuromod_system ||= Legion::Extensions::Agentic::Homeostasis::Neuromodulation::Helpers::ModulatorSystem.new
              end
            end
          end
        end
      end
    end
  end
end
