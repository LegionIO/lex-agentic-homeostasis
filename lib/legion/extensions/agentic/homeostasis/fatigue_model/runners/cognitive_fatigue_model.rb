# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module FatigueModel
          module Runners
            module CognitiveFatigueModel
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def process_cognitive_task(channel_name:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.process_task(channel_name: channel_name)
                log.debug("[cognitive_fatigue] task: channel=#{channel_name} energy=#{result[:energy]} label=#{result[:label]}")
                reply = { success: true, channel: result, overall_fatigue: engine.overall_fatigue.round(4) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} fatigue=#{reply[:overall_fatigue]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def rest_cognitive_channel(channel_name:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.rest_channel(channel_name: channel_name)
                log.debug("[cognitive_fatigue] rest channel: channel=#{channel_name} energy=#{result[:energy]}")
                reply = { success: true, channel: result }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} energy=#{result[:energy]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def rest_all_channels(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.rest_all
                log.debug("[cognitive_fatigue] rest all: overall=#{result[:overall_fatigue]}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} fatigue=#{result[:overall_fatigue]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def channel_fatigue_status(channel_name:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.channel_status(channel_name: channel_name)
                log.debug("[cognitive_fatigue] status: channel=#{channel_name} energy=#{result[:energy]}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} energy=#{result[:energy]} duration_ms=#{elapsed_ms.round(3)}")
                result.merge(success: true)
              end

              def overall_fatigue_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                fatigue = engine.overall_fatigue
                most_fatigued = engine.most_fatigued_channel
                log.debug("[cognitive_fatigue] overall: fatigue=#{fatigue.round(4)}")
                reply = {
                  success:               true,
                  overall_fatigue:       fatigue.round(4),
                  most_fatigued:         most_fatigued,
                  channels_needing_rest: engine.channels_needing_rest
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} fatigue=#{reply[:overall_fatigue]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def fatigue_recommendations(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                recommendations = engine.delegation_recommendations
                needs_rest      = engine.channels_needing_rest
                log.debug("[cognitive_fatigue] recommendations: delegate=#{recommendations.size} rest=#{needs_rest.size}")
                reply = {
                  success:           true,
                  delegate:          recommendations,
                  rest:              needs_rest,
                  any_action_needed: recommendations.any? || needs_rest.any?
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} delegations=#{recommendations.size} rest=#{needs_rest.size} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def cognitive_quality_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = engine.quality_report
                log.debug("[cognitive_fatigue] quality: channels=#{report.keys.join(',')}")
                reply = { success: true, quality: report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} channels=#{report.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def update_cognitive_fatigue_model(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fatigue_model] action=#{__method__} operation=rest_depleted")
                depleted = engine.channels_needing_rest
                rested_channels = depleted.map { |ch| engine.rest_channel(channel_name: ch[:name]) }
                log.info("[cognitive_fatigue] model updated: #{depleted.size} depleted channels rested")
                reply = { success: true, rested: depleted.size, channels: rested_channels, overall_fatigue: engine.overall_fatigue.round(4) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} rested=#{depleted.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: __method__)
                { success: false, rested: 0, channels: [], error: e.message }
              end

              def cognitive_fatigue_model_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[fatigue_model] action=#{__method__} phase=start")
                reply = engine.to_h.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[fatigue_model] action=#{__method__} result=reported duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Homeostasis::FatigueModel::Helpers::FatigueEngine.new
              end
            end
          end
        end
      end
    end
  end
end
