# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/constants'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/cognitive_variable'
require 'legion/extensions/agentic/homeostasis/homeostasis/helpers/homeostasis_engine'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Homeostasis
          module Runners
            module CognitiveHomeostasis
              include Legion::Logging::Helper
              extend self

              ENGINE_INIT_LOCK = Mutex.new.freeze
              private_constant :ENGINE_INIT_LOCK

              def create_cognitive_variable(name:, category: nil, setpoint: nil,
                                            tolerance: nil, correction_rate: nil,
                                            initial_value: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} custom_setpoint=#{!setpoint.nil?} category_supplied=#{!category.nil?}")
                var = engine.create_variable(
                  name:            name,
                  category:        category,
                  setpoint:        setpoint,
                  tolerance:       tolerance,
                  correction_rate: correction_rate,
                  initial_value:   initial_value
                )
                unless var
                  disabled = Legion::Extensions::Agentic::Homeostasis.settings[:variables][:max_variables].zero?
                  log.warn("[homeostasis] action=#{__method__} reason=#{disabled ? :capacity_disabled : :unknown_category}")
                  return { success: false, error: disabled ? 'variable capacity disabled' : 'unknown variable category' }
                end

                reply = { success: true }.merge(var.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} created=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def perturb_variable(variable_id:, amount:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} scope=one")
                result = engine.perturb(variable_id: variable_id, amount: amount)
                unless result
                  log.warn("[homeostasis] action=#{__method__} reason=variable_not_found")
                  return { success: false, error: 'variable not found' }
                end

                reply = { success: true }.merge(result.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} updated=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def correct_variable(variable_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} scope=one")
                result = engine.correct(variable_id: variable_id)
                unless result
                  log.warn("[homeostasis] action=#{__method__} reason=variable_not_found")
                  return { success: false, error: 'variable not found' }
                end

                reply = { success: true }.merge(result.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} corrected=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def correct_all_variables(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} scope=all")
                corrected = engine.correct_all
                reply = { success: true, corrected: corrected }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} corrected=#{corrected} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def drift_all_variables(rate: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} custom_rate=#{!rate.nil?}")
                count = engine.drift_all(rate: rate)
                reply = { success: true, drifted: count }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} drifted=#{count} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def reset_variable(variable_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} scope=one")
                result = engine.reset_variable(variable_id: variable_id)
                unless result
                  log.warn("[homeostasis] action=#{__method__} reason=variable_not_found")
                  return { success: false, error: 'variable not found' }
                end

                reply = { success: true }.merge(result.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} reset=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def out_of_range_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} filter=out_of_range")
                vars = engine.out_of_range_variables
                reply = { success: true, count: vars.size, variables: vars.map(&:to_h) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def variables_by_category_report(category:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} filter=category")
                vars = engine.variables_by_category(category: category)
                reply = { success: true, category: category.to_sym, count: vars.size, variables: vars.map(&:to_h) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def most_deviated_report(limit: Legion::Extensions::Agentic::Homeostasis.settings[:variables][:report_limit], **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} limit=#{limit}")
                vars = engine.most_deviated(limit: limit)
                reply = { success: true, limit: limit, variables: vars.map(&:to_h) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} count=#{vars.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def homeostasis_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} source=variables")
                reply = engine.homeostasis_report.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} variables=#{reply[:total_variables]} outside=#{reply[:out_of_range_count]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def update_cognitive_homeostasis(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} operation=correct_all")
                corrected = engine.correct_all
                reply = { success: true, corrected: corrected, stats: engine.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} corrected=#{corrected} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def cognitive_homeostasis_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[homeostasis] action=#{__method__} source=variables")
                reply = engine.to_h.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[homeostasis] action=#{__method__} variables=#{reply[:total_variables]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def engine(**)
                @engine || ENGINE_INIT_LOCK.synchronize do
                  @engine ||= Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::HomeostasisEngine.new
                end
              end
            end
          end
        end
      end
    end
  end
end
