# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Furnace
          module Runners
            module CognitiveFurnace
              include Legion::Logging::Helper
              extend self

              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def add_ore(ore_type: nil, domain: nil, content: nil, purity: 0.5, impurity: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[furnace] action=#{__method__} custom_engine=#{!engine.nil?}")
                unless ore_type
                  log.warn("[furnace] action=#{__method__} reason=missing_ore_type")
                  return { success: false, reason: :missing_ore_type }
                end
                unless domain
                  log.warn("[furnace] action=#{__method__} reason=missing_domain")
                  return { success: false, reason: :missing_domain }
                end
                unless content
                  log.warn("[furnace] action=#{__method__} reason=missing_content")
                  return { success: false, reason: :missing_content }
                end

                unless Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::Constants::ORE_TYPES.include?(ore_type.to_sym)
                  log.warn("[furnace] action=#{__method__} reason=invalid_ore_type")
                  return { success: false, reason: :invalid_ore_type, valid: Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::Constants::ORE_TYPES }
                end

                result = furnace(engine).add_ore(
                  ore_type: ore_type.to_sym,
                  domain:   domain,
                  content:  content,
                  purity:   purity.to_f,
                  impurity: impurity&.to_f
                )

                log.debug("[furnace] add_ore: type=#{ore_type} domain=#{domain} added=#{result[:added]}")
                reply = result[:added] ? { success: true }.merge(result) : { success: false }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[furnace] action=#{__method__} reason=operation_refused") unless reply[:success]
                log.info("[furnace] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def create_crucible(capacity: 10, temperature: 0.0, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = furnace(engine).create_crucible(
                  capacity:    capacity.to_i,
                  temperature: temperature.to_f
                )

                log.debug("[furnace] create_crucible: capacity=#{capacity} created=#{result[:created]}")
                reply = result[:created] ? { success: true }.merge(result) : { success: false }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[furnace] action=#{__method__} reason=operation_refused") unless reply[:success]
                log.info("[furnace] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def load_ore(ore_id: nil, crucible_id: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[furnace] action=#{__method__} custom_engine=#{!engine.nil?}")
                unless ore_id
                  log.warn("[furnace] action=#{__method__} reason=missing_ore_id")
                  return { success: false, reason: :missing_ore_id }
                end
                unless crucible_id
                  log.warn("[furnace] action=#{__method__} reason=missing_crucible_id")
                  return { success: false, reason: :missing_crucible_id }
                end

                result = furnace(engine).load_ore(ore_id: ore_id, crucible_id: crucible_id)
                log.debug("[furnace] load_ore: ore=#{ore_id[0..7]} crucible=#{crucible_id[0..7]} loaded=#{result[:loaded]}")
                reply = result[:loaded] ? { success: true }.merge(result) : { success: false }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[furnace] action=#{__method__} reason=operation_refused") unless reply[:success]
                log.info("[furnace] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def heat(crucible_id: nil, rate: Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::Constants::HEAT_RATE, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[furnace] action=#{__method__} custom_engine=#{!engine.nil?}")
                unless crucible_id
                  log.warn("[furnace] action=#{__method__} reason=missing_crucible_id")
                  return { success: false, reason: :missing_crucible_id }
                end

                result = furnace(engine).heat_crucible(crucible_id: crucible_id, rate: rate.to_f)
                log.debug("[furnace] heat: crucible=#{crucible_id[0..7]} after=#{result[:after]} label=#{result[:label]}")
                reply = result[:heated] ? { success: true }.merge(result) : { success: false }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[furnace] action=#{__method__} reason=operation_refused") unless reply[:success]
                log.info("[furnace] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def smelt(crucible_id: nil, alloy_type: nil, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[furnace] action=#{__method__} custom_engine=#{!engine.nil?}")
                unless crucible_id
                  log.warn("[furnace] action=#{__method__} reason=missing_crucible_id")
                  return { success: false, reason: :missing_crucible_id }
                end

                alloy_sym = alloy_type&.to_sym
                if alloy_sym && !Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::Constants::ALLOY_TYPES.include?(alloy_sym)
                  log.warn("[furnace] action=#{__method__} reason=invalid_alloy_type")
                  return { success: false, reason: :invalid_alloy_type, valid: Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::Constants::ALLOY_TYPES }
                end

                result = furnace(engine).smelt(crucible_id: crucible_id, alloy_type: alloy_sym)
                log.debug("[furnace] smelt: crucible=#{crucible_id[0..7]} smelted=#{result[:smelted]}")
                reply = result[:smelted] ? { success: true }.merge(result) : { success: false }.merge(result)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[furnace] action=#{__method__} reason=operation_refused") unless reply[:success]
                log.info("[furnace] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def list_ores(limit: 50, engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                fe = furnace(engine)
                ores = fe.ores.values.first(limit.to_i).map(&:to_h)
                log.debug("[furnace] list_ores: count=#{ores.size}")
                reply = { success: true, ores: ores, total: fe.ores.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[furnace] action=#{__method__} count=#{ores.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              def furnace_status(engine: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = furnace(engine).furnace_report
                log.debug("[furnace] status: ores=#{report[:ore_count]} crucibles=#{report[:crucible_count]} alloys=#{report[:alloy_count]}")
                reply = { success: true, report: report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[furnace] action=#{__method__} ores=#{report[:ore_count]} crucibles=#{report[:crucible_count]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue ArgumentError => e
                handle_exception(e, level: :warn, operation: __method__)
                { success: false, reason: :argument_error, message: e.message }
              end

              private

              def furnace(engine)
                return engine if engine.is_a?(Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::FurnaceEngine)

                @furnace ||= Legion::Extensions::Agentic::Homeostasis::Furnace::Helpers::FurnaceEngine.new
              end

              def log_debug(msg)
                log.debug(msg)
              end
            end
          end
        end
      end
    end
  end
end
