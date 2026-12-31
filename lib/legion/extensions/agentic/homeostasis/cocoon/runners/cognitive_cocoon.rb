# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Cocoon
          module Runners
            module CognitiveCocoon
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              def create_cocoon(cocoon_type:, domain:, content: '', maturity: nil,
                                protection: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                cocoon = eng.create_cocoon(
                  cocoon_type: cocoon_type,
                  domain:      domain,
                  content:     content,
                  maturity:    maturity,
                  protection:  protection
                )
                reply = { success: true, cocoon: cocoon.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[cocoon] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def gestate_all(rate: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                eng.gestate_all!(rate || Legion::Extensions::Agentic::Homeostasis::Cocoon::Helpers::Constants::MATURITY_RATE)
                reply = { success: true }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[cocoon] action=#{__method__} result=advanced duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def harvest_ready(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                emerged = eng.harvest_ready
                reply = { success: true, count: emerged.size, emerged: emerged }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[cocoon] action=#{__method__} count=#{emerged.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def force_emerge(id:, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                result = eng.force_emerge(id)
                reply = result.merge(success: result[:error].nil?)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[cocoon] action=#{__method__} reason=emergence_failed") unless reply[:success]
                log.info("[cocoon] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def cocoon_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                report = eng.incubator_report
                reply = { success: true, **report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[cocoon] action=#{__method__} cocoons=#{reply[:total_cocoons]} ready=#{reply[:ready_count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def list_by_stage(stage:, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[cocoon] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = engine || @default_engine
                cocoons = eng.by_stage(stage)
                reply = { success: true, stage: stage, count: cocoons.size, cocoons: cocoons.map(&:to_h) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[cocoon] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end
            end
          end
        end
      end
    end
  end
end
