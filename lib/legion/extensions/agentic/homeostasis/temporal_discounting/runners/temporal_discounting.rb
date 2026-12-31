# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module TemporalDiscounting
          module Runners
            module TemporalDiscounting
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def create_temporal_reward(label:, amount:, delay:, domain: :general, discount_rate: nil, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                reward = engine.create_reward(label: label, amount: amount, delay: delay,
                                              domain: domain, discount_rate: discount_rate)
                log.debug("[temporal_discounting] created reward id=#{reward.id[0..7]} " \
                          "sv=#{reward.subjective_value.round(4)} label=#{label}")
                reply = { success: true, reward: reward.to_h }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} result=created duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def compare_temporal_rewards(reward_a_id:, reward_b_id:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.compare_rewards(reward_a_id: reward_a_id, reward_b_id: reward_b_id)
                log.debug("[temporal_discounting] compare preferred=#{result[:preferred]}")
                reply = { success: !result.key?(:error), **result }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[temporal_discounting] action=#{__method__} reason=reward_unavailable") unless reply[:success]
                log.info("[temporal_discounting] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def check_worth_waiting(reward_id:, threshold: 0.3, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.worth_waiting_for?(reward_id: reward_id, threshold: threshold)
                log.debug("[temporal_discounting] worth_waiting=#{result[:worth_waiting]} id=#{reward_id[0..7]}")
                reply = { success: !result.key?(:error), **result }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[temporal_discounting] action=#{__method__} reason=reward_unavailable") unless reply[:success]
                log.info("[temporal_discounting] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def immediate_vs_delayed_comparison(immediate_amount:, delayed_amount:, delay:, domain: :general, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.immediate_vs_delayed(
                  immediate_amount: immediate_amount,
                  delayed_amount:   delayed_amount,
                  delay:            delay,
                  domain:           domain
                )
                log.debug("[temporal_discounting] imm_vs_delayed preferred=#{result[:preferred]}")
                reply = { success: true, **result }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} result=complete duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def compute_optimal_delay(reward_id:, min_value: 0.5, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                result = engine.optimal_delay(reward_id: reward_id, min_value: min_value)
                log.debug("[temporal_discounting] optimal_delay=#{result[:max_delay]} id=#{reward_id[0..7]}")
                reply = { success: !result.key?(:error), **result }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.warn("[temporal_discounting] action=#{__method__} reason=reward_unavailable") unless reply[:success]
                log.info("[temporal_discounting] action=#{__method__} success=#{reply[:success]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def temporal_patience_report(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                report = engine.patience_report
                log.debug("[temporal_discounting] patience_report total=#{report[:total_rewards]}")
                reply = { success: true, **report }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} rewards=#{report[:total_rewards]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def set_domain_discount_rate(domain:, rate:, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                engine.set_domain_rate(domain: domain, rate: rate)
                log.debug("[temporal_discounting] set domain=#{domain} rate=#{rate}")
                reply = { success: true, domain: domain, rate: engine.get_domain_rate(domain) }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} result=updated duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def most_valuable_rewards(limit: 5, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                rewards = engine.most_valuable(limit: limit)
                log.debug("[temporal_discounting] most_valuable count=#{rewards.size}")
                reply = { success: true, rewards: rewards.map(&:to_h), count: rewards.size }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} count=#{reply[:count]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def update_temporal_discounting(min_value: 0.05, **)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                prune_result = engine.prune_expired(min_value: min_value)
                stats = engine.to_h
                log.debug("[temporal_discounting] update pruned=#{prune_result[:pruned]} " \
                          "remaining=#{prune_result[:remaining]}")
                reply = { success: true, pruned: prune_result[:pruned], remaining: prune_result[:remaining], stats: stats }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} pruned=#{reply[:pruned]} remaining=#{reply[:remaining]} " \
                         "duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              def temporal_discounting_stats(**)
                started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                stats = engine.to_h
                log.debug("[temporal_discounting] stats total=#{stats[:total_rewards]}")
                reply = { success: true, **stats }
                elapsed_ms = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                log.info("[temporal_discounting] action=#{__method__} rewards=#{stats[:total_rewards]} duration_ms=#{elapsed_ms.round(3)}")
                reply
              rescue StandardError => e
                raise if e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :warn, operation: __method__)
                { success: false, error: e.message }
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Homeostasis::TemporalDiscounting::Helpers::DiscountingEngine.new
              end
            end
          end
        end
      end
    end
  end
end
