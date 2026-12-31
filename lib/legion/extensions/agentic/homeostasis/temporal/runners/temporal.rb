# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Temporal
          module Runners
            module Temporal
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if defined?(Legion::Extensions::Helpers::Lex)

              def mark_event(event:, domain: :general, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} operation=record")
                key = temporal_store.record_event(event, domain: domain)
                count = temporal_store.perception.event_count(event, domain: domain)
                reply = { success: true, marked: true, key: key, event: event, domain: domain, total_occurrences: count }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} occurrences=#{count} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def elapsed_since(event:, domain: :general, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} source=event_history")
                elapsed = temporal_store.elapsed(event, domain: domain)
                reply = if elapsed
                          { success: true, event: event, domain: domain, elapsed_seconds: elapsed, human: humanize_duration(elapsed) }
                        else
                          { success: true, event: event, domain: domain, elapsed_seconds: nil, reason: :no_record }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} found=#{!elapsed.nil?} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def set_deadline(id:, at:, description: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} description=#{!description.nil?}")
                temporal_store.perception.set_deadline(id, at: at, description: description)
                reply = { success: true, set: true, id: id, at: at, description: description }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} set=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def check_deadlines(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} scope=all")
                reply = {
                  success:  true,
                  overdue:  temporal_store.perception.overdue_deadlines,
                  upcoming: temporal_store.perception.upcoming_deadlines,
                  urgency:  temporal_store.perception.overall_urgency,
                  total:    temporal_store.perception.deadlines.size
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} deadlines=#{reply[:total]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def update_time_perception(tick_results: {}, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} tick_fields=#{tick_results.size}")
                arousal = extract_arousal(tick_results)
                load = extract_cognitive_load(tick_results)
                rate = temporal_store.perception.update_subjective_time(arousal: arousal, cognitive_load: load)
                reply = {
                  success:         true,
                  subjective_rate: rate,
                  interpretation:  interpret_rate(rate),
                  overall_urgency: temporal_store.perception.overall_urgency,
                  overdue_count:   temporal_store.perception.overdue_deadlines.size
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} overdue=#{reply[:overdue_count]} rate=#{rate} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def predict_event(event:, domain: :general, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} source=event_history")
                prediction = temporal_store.predict_next(event, domain: domain)
                reply = if prediction
                          { success: true, prediction: prediction, event: event, domain: domain }
                        else
                          { success: true, prediction: nil, reason: :insufficient_data }
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} predicted=#{!prediction.nil?} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def temporal_patterns(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} source=events")
                reply = {
                  success:  true,
                  all:      temporal_store.all_patterns,
                  periodic: temporal_store.periodic_patterns,
                  count:    temporal_store.patterns.size
                }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def temporal_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[temporal] action=#{__method__} source=events")
                reply = temporal_store.temporal_summary.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal] action=#{__method__} result=reported duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              private

              def extract_arousal(tick_results)
                emotion = tick_results[:emotional_evaluation]
                return 0.5 unless emotion.is_a?(Hash)

                emotion[:arousal] || 0.5
              end

              def extract_cognitive_load(tick_results)
                elapsed = tick_results[:elapsed] || 0
                budget = tick_results[:budget] || 1
                return 0.5 if budget.zero?

                (elapsed.to_f / budget).clamp(0.0, 1.0)
              end

              def humanize_duration(seconds)
                if seconds < 60
                  "#{seconds.round(1)}s"
                elsif seconds < 3600
                  "#{(seconds / 60).round(1)}m"
                elsif seconds < 86_400
                  "#{(seconds / 3600).round(1)}h"
                else
                  "#{(seconds / 86_400).round(1)}d"
                end
              end

              def interpret_rate(rate)
                if rate > 1.5
                  :time_crawling
                elsif rate > 1.1
                  :time_slow
                elsif rate < 0.7
                  :time_flying
                elsif rate < 0.9
                  :time_fast
                else
                  :normal
                end
              end
            end
          end
        end
      end
    end
  end
end
