# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Metabolism
          module Runners
            module CognitiveMetabolism
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def create_reserve(max_energy: Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::Constants::MAX_ENERGY,
                                 metabolic_rate: Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::Constants::RESTING_METABOLIC_RATE,
                                 efficiency: 1.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                reserve = engine.create_reserve(max_energy: max_energy, metabolic_rate: metabolic_rate, efficiency: efficiency)
                log.debug("[cognitive_metabolism] reserve created: id=#{reserve.id} max_energy=#{reserve.max_energy}")
                reply = { success: true, reserve: reserve.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def spend_energy(reserve_id:, operation_type:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.spend_energy(reserve_id: reserve_id, operation_type: operation_type)
                log.debug("[cognitive_metabolism] spend: reserve=#{reserve_id} op=#{operation_type} " \
                          "spent=#{result[:actual_spent]} state=#{result[:state]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} spent=#{result[:actual_spent]} state=#{result[:state]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def recover(reserve_id:, duration: 1.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.recover(reserve_id: reserve_id, duration: duration)
                log.debug("[cognitive_metabolism] recover: reserve=#{reserve_id} " \
                          "gained=#{result[:energy_gained]} state=#{result[:state]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} gained=#{result[:energy_gained]} state=#{result[:state]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def catabolize(reserve_id:, complexity: 1.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.catabolize(reserve_id: reserve_id, complexity: complexity)
                log.debug("[cognitive_metabolism] catabolize: reserve=#{reserve_id} " \
                          "complexity=#{complexity} gained=#{result[:energy_gained]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} gained=#{result[:energy_gained]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def anabolize(reserve_id:, energy_cost: 5.0, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.anabolize(reserve_id: reserve_id, energy_cost: energy_cost)
                log.debug("[cognitive_metabolism] anabolize: reserve=#{reserve_id} " \
                          "cost=#{energy_cost} value=#{result[:structure_value]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} value=#{result[:structure_value]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def metabolic_status(reserve_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.metabolic_report(reserve_id: reserve_id)
                log.debug("[cognitive_metabolism] status: reserve=#{reserve_id} state=#{result[:reserve][:state]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} state=#{result[:reserve][:state]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def run_cycle(reserve_id:, operations: [], **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.run_cycle(reserve_id: reserve_id, operations: operations)
                log.debug("[cognitive_metabolism] cycle: reserve=#{reserve_id} " \
                          "ops=#{result[:cycle_count]} spent=#{result[:energy_spent_this_cycle]} state=#{result[:reserve_state]}")
                reply = { success: true }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[metabolism] action=#{__method__} operations=#{result[:cycle_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def run_all_cycles(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[metabolism] action=#{__method__} scope=all_reserves")
                reserves = engine.all_reserves
                if reserves.empty?
                  log.info('[cognitive_metabolism] run_all_cycles: no reserves to cycle')
                  elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                  log.info("[metabolism] action=#{__method__} cycled=0 duration_ms=#{elapsed_ms.round(3)}")
                  return { success: true, cycled: 0, reserves: 0, results: [], failures: [] }
                end

                results  = []
                failures = []

                reserves.each_key do |id|
                  result = engine.run_cycle(reserve_id: id, operations: [])
                  log.debug("[cognitive_metabolism] auto-cycle: reserve=#{id} state=#{result[:reserve_state]}")
                  results << result
                rescue StandardError => e
                  raise if e.is_a?(NameError) || e.is_a?(TypeError)

                  handle_exception(e, level: :error, operation: __method__)
                  failures << { reserve_id: id, error: e.message }
                end

                log.info("[cognitive_metabolism] run_all_cycles: #{results.size}/#{reserves.size} reserves cycled")
                reply = { success: failures.empty?, cycled: results.size, reserves: reserves.size, results: results, failures: failures }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[metabolism] action=#{__method__} failures=#{failures.size}") if failures.any?
                log.info("[metabolism] action=#{__method__} cycled=#{results.size} failed=#{failures.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: __method__)
                { success: false, cycled: 0, reserves: 0, results: [], failures: [], error: e.message }
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::MetabolismEngine.new
              end
            end
          end
        end
      end
    end
  end
end
