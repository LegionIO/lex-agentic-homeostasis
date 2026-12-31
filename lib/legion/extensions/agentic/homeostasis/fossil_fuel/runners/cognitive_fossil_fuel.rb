# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module FossilFuel
          module Runners
            module CognitiveFossilFuel
              include Legion::Logging::Helper
              extend self

              def create_reserve(fuel_type:, domain:, content:,
                                 volume: nil, quality: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fossil_fuel] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = resolve_engine(engine)
                r   = eng.create_reserve(fuel_type: fuel_type, domain: domain,
                                         content: content, volume: volume, quality: quality)
                reply = { success: true, reserve: r.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fossil_fuel] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def extract(reserve_id:, rate: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fossil_fuel] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng  = resolve_engine(engine)
                opts = { reserve_id: reserve_id }
                opts[:rate] = rate if rate
                result = eng.extract(**opts)
                reply = { success: true, reserve: result[:reserve].to_h,
                  extracted: result[:extracted] }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fossil_fuel] action=#{__method__} extracted=#{reply[:extracted]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def combust(reserve_id:, amount: nil, grade: :crude, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fossil_fuel] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng    = resolve_engine(engine)
                result = eng.combust(reserve_id: reserve_id, amount: amount, grade: grade)
                reply = { success: true, combustion: result[:combustion].to_h,
                  reserve: result[:reserve].to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fossil_fuel] action=#{__method__} result=combusted duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def list_reserves(engine: nil, fuel_type: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fossil_fuel] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng     = resolve_engine(engine)
                results = eng.all_reserves
                results = results.select { |r| r.fuel_type == fuel_type.to_sym } if fuel_type
                reply = { success: true, reserves: results.map(&:to_h), count: results.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fossil_fuel] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def fuel_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fossil_fuel] action=#{__method__} custom_engine=#{!engine.nil?}")
                eng = resolve_engine(engine)
                reply = { success: true, report: eng.fuel_report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fossil_fuel] action=#{__method__} reserves=#{reply[:report][:total_reserves]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              private

              def resolve_engine(engine)
                engine || default_engine
              end

              def default_engine
                @default_engine ||= Legion::Extensions::Agentic::Homeostasis::FossilFuel::Helpers::FuelEngine.new
              end
            end
          end
        end
      end
    end
  end
end
