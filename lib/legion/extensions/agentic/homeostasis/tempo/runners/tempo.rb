# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Tempo
          module Runners
            module Tempo
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def set_tempo_baseline(domain:, tempo:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                tempo_engine.set_baseline(domain: domain, tempo: tempo)
                log.debug("[cognitive_tempo] baseline set: domain=#{domain} tempo=#{tempo.round(2)}")
                reply = { success: true, domain: domain, baseline: tempo }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} result=baseline_set duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def record_tempo(domain:, current_tempo:, task_requirement:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                record = tempo_engine.record_tempo(
                  domain:           domain,
                  current_tempo:    current_tempo,
                  task_requirement: task_requirement
                )
                log.debug("[cognitive_tempo] recorded: domain=#{domain} " \
                          "current=#{current_tempo.round(2)} " \
                          "requirement=#{task_requirement.round(2)} " \
                          "mismatch=#{record.mismatch.round(3)} " \
                          "label=#{record.mismatch_label}")
                reply = record.to_h.merge(success: true)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} mismatch=#{record.mismatch_label} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def adapt_tempo(domain:, target:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                record = tempo_engine.adapt_tempo(domain: domain, target: target)
                unless record
                  log.debug("[cognitive_tempo] adapt: no records for domain=#{domain}")
                  elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                  log.info("[tempo] action=#{__method__} adapted=false reason=no_records duration_ms=#{elapsed_ms.round(3)}")
                  return { success: false, adapted: false, domain: domain }
                end

                log.debug("[cognitive_tempo] adapted: domain=#{domain} current=#{record.current_tempo.round(2)} target=#{target.round(2)}")
                reply = { success: true, adapted: true }.merge(record.to_h)
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} adapted=true duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def tempo_status(domain: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                reply = if domain
                          record = tempo_engine.records[domain]&.last
                          if record
                            log.debug("[cognitive_tempo] status: domain=#{domain} tempo=#{record.current_tempo.round(2)} mismatch=#{record.mismatch_label}")
                            { success: true, found: true }.merge(record.to_h)
                          else
                            log.debug("[cognitive_tempo] status: domain=#{domain} not found")
                            { success: false, found: false, domain: domain }
                          end
                        else
                          report = tempo_engine.tempo_report
                          log.debug("[cognitive_tempo] report: domains=#{report[:domains].size} avg_mismatch=#{report[:average_mismatch].round(3)}")
                          report.merge(success: true)
                        end
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} filtered=#{!domain.nil?} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def domains_in_sync(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = tempo_engine.domains_in_sync
                log.debug("[cognitive_tempo] in_sync: count=#{result.size}")
                reply = { success: true, domains: result, count: result.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def domains_mismatched(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = tempo_engine.domains_mismatched
                log.debug("[cognitive_tempo] mismatched: count=#{result.size}")
                reply = { success: true, domains: result, count: result.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              end

              def tempo_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = tempo_engine.tempo_report
                log.debug("[cognitive_tempo] report: total_records=#{report[:total_records]}")
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} records=#{report[:total_records]} duration_ms=#{elapsed_ms.round(3)}")
                report.merge(success: true)
              end

              def run_tempo_adaptation(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                log.debug("[tempo] action=#{__method__} scope=mismatched_domains")
                mismatched = tempo_engine.domains_mismatched
                adapted = mismatched.filter_map do |domain|
                  latest = tempo_engine.records[domain]&.last
                  next unless latest

                  record = tempo_engine.adapt_tempo(domain: domain, target: latest.task_tempo_requirement)
                  record&.to_h
                end

                log.info("[cognitive_tempo] adaptation cycle: #{adapted.size}/#{mismatched.size} domains adapted")
                reply = { success: true, adapted: adapted.size, domains: mismatched.size, results: adapted }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[tempo] action=#{__method__} candidates=#{mismatched.size} adapted=#{adapted.size} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: __method__)
                { success: false, adapted: 0, domains: 0, error: e.message }
              end

              private

              def tempo_engine
                @tempo_engine ||= Legion::Extensions::Agentic::Homeostasis::Tempo::Helpers::TempoEngine.new
              end
            end
          end
        end
      end
    end
  end
end
