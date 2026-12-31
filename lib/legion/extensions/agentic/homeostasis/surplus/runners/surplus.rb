# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Surplus
          module Runners
            module Surplus
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def surplus_status(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = surplus_engine.surplus_report
                log.debug("[cognitive_surplus] status surplus=#{report[:available_surplus].round(2)} " \
                          "label=#{report[:surplus_label]} quality=#{report[:quality_label]}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} availability=#{report[:surplus_label]} duration_ms=#{elapsed_ms.round(3)}")
                report.merge(success: true)
              end

              def allocate_surplus(activity_type:, amount: Legion::Extensions::Agentic::Homeostasis::Surplus::Helpers::Constants::SURPLUS_THRESHOLD, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.allocate!(activity_type: activity_type, amount: amount)
                if result[:allocated]
                  log.info("[cognitive_surplus] allocated #{amount.round(2)} to " \
                           "#{activity_type} quality=#{result[:quality].round(2)} id=#{result[:allocation_id][0..7]}")
                else
                  log.debug("[cognitive_surplus] allocate failed: #{result[:reason]}")
                end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[surplus] action=#{__method__} reason=#{result[:reason]}") unless result[:allocated]
                log.info("[surplus] action=#{__method__} allocated=#{result[:allocated]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: result[:allocated])
              end

              def release_surplus(allocation_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.release!(allocation_id: allocation_id)
                if result[:released]
                  log.info("[cognitive_surplus] released allocation #{allocation_id[0..7]} amount=#{result[:amount].round(2)}")
                else
                  log.debug("[cognitive_surplus] release failed: #{result[:reason]} id=#{allocation_id[0..7]}")
                end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[surplus] action=#{__method__} reason=#{result[:reason]}") unless result[:released]
                log.info("[surplus] action=#{__method__} released=#{result[:released]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: result[:released])
              end

              def commit_capacity(amount:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.commit!(amount: amount)
                log.debug("[cognitive_surplus] committed #{amount.round(2)} committed=#{result[:committed].round(2)} " \
                          "surplus=#{result[:available_surplus].round(2)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} committed=#{result[:committed]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def uncommit_capacity(amount:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.uncommit!(amount: amount)
                log.debug("[cognitive_surplus] uncommitted #{amount.round(2)} committed=#{result[:committed].round(2)} " \
                          "surplus=#{result[:available_surplus].round(2)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} committed=#{result[:committed]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def replenish_surplus(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.replenish!
                log.debug("[cognitive_surplus] replenished gained=#{result[:gained].round(2)} " \
                          "surplus=#{result[:available_surplus].round(2)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} gained=#{result[:gained]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def deplete_surplus(amount:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = surplus_engine.deplete!(amount: amount)
                log.debug("[cognitive_surplus] depleted amount=#{result[:amount].round(2)} " \
                          "surplus=#{result[:available_surplus].round(2)}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} remaining=#{result[:available_surplus]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def surplus_allocations(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                allocations = surplus_engine.allocations.values.select(&:active?).map(&:to_h)
                log.debug("[cognitive_surplus] allocations count=#{allocations.size}")
                reply = { success: true, allocations: allocations, count: allocations.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[surplus] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def surplus_engine
                @surplus_engine ||= Legion::Extensions::Agentic::Homeostasis::Surplus::Helpers::SurplusEngine.new
              end
            end
          end
        end
      end
    end
  end
end
