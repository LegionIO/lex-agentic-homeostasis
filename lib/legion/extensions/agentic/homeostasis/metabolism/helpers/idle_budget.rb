# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/settings'
require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Metabolism
          module Helpers
            # The caller serializes each transition and owns the resulting snapshot.
            module IdleBudget
              MAX_TIMESTAMP = 9_223_372_036_854_775_807
              TOKEN = /\A[0-9a-f]{64}\z/
              V1_FIELDS = %i[version scope at debits leased failures delay].freeze
              V2_FIELDS = %i[version scope at debits leased failures delay policy].freeze
              LIMITS = %i[capacity window_seconds lease_seconds max_failures max_backoff_seconds].freeze
              OUTCOMES = %i[busy timeout provider_missing invalid_response error].freeze

              class << self
                include Legion::Logging::Helper

                def idle_budget(scope:, now:, state: nil, event: :reserve, attempt_id: nil, outcome: nil, **)
                  started = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond)
                  log.debug("Idle budget checking saved=#{!state.nil?} attempt=#{!attempt_id.nil?}")
                  decision = transition(scope: scope, now: now, state: state, event: event, attempt_id: attempt_id, outcome: outcome)
                  duration = ::Process.clock_gettime(::Process::CLOCK_MONOTONIC, :float_millisecond) - started
                  message = "Idle budget reason=#{decision[:reason]} remaining=#{decision[:remaining]} duration_ms=#{duration.round(3)}"
                  failure = OUTCOMES.find { |kind| kind.to_s == outcome.to_s } if decision[:reason] == :finished
                  if failure
                    log.warn("#{message} outcome=#{failure}")
                  elsif %i[ready reserved finished budget_exhausted in_flight backoff duplicate].include?(decision[:reason])
                    log.info(message)
                  else
                    log.warn(message)
                  end
                  decision
                end

                def valid_idle_budget?(scope:, state:, **)
                  valid = token?(value: scope) && (state.nil? || !snapshot(state: state, scope: scope).nil?)
                  log.warn('Idle budget snapshot rejected reason=invalid_state') unless valid
                  valid
                end

                private

                def transition(scope:, now:, state:, event:, attempt_id:, outcome:)
                  saved = snapshot(state: state, scope: scope) unless state.nil?
                  return result(reason: :invalid_state, state: state) unless token?(value: scope) && (state.nil? || saved)

                  # An outstanding lease settles on the terms under which it was issued.
                  finishing = event.to_s == 'finish'
                  policy = if finishing && saved
                             saved[:policy]
                           else
                             settings = Legion::Extensions::Agentic::Homeostasis.settings
                             validated_policy(value: settings[:idle_budget]) if settings.is_a?(Hash)
                           end
                  return result(reason: :invalid_settings, state: state) unless policy
                  return result(reason: :invalid_time, state: state) unless clock?(seconds: now, policy: policy)
                  return result(reason: :clock_reversed, state: state, retry_at: saved[:at]) if saved && now < saved[:at]

                  active = active_debits(saved: saved, now: now, policy: policy)
                  remaining = [policy[:capacity] - active.size, 0].max
                  context = { state: state, saved: saved, now: now, policy: policy, active: active, remaining: remaining }
                  return finish(attempt_id: attempt_id, outcome: outcome, **context) if finishing

                  availability(event: event, **context) || reserve(scope: scope, attempt_id: attempt_id, **context)
                end

                def validated_policy(value:)
                  policy = normalize(value: value, keys: LIMITS + [:backoff_seconds])
                  return unless policy && LIMITS.all? { |key| positive_integer?(value: policy[key]) }
                  return if policy[:lease_seconds] > policy[:window_seconds]

                  backoff = normalize(value: policy[:backoff_seconds], keys: OUTCOMES)
                  return unless backoff&.values&.all? { |base| positive_integer?(value: base) }

                  policy.merge(backoff_seconds: backoff.freeze).freeze
                end

                def positive_integer?(value:)
                  value.is_a?(Integer) && value.between?(1, MAX_TIMESTAMP)
                end

                def normalize(value:, keys:)
                  return unless value.is_a?(Hash) && value.length == keys.length
                  return unless keys.all? { |key| value.key?(key) || value.key?(key.to_s) }

                  keys.to_h { |key| [key, value.key?(key) ? value[key] : value[key.to_s]] }
                end

                def token?(value:)
                  value.is_a?(String) && value.bytesize == 64 && value.ascii_only? && TOKEN.match?(value)
                end

                def clock?(seconds:, policy:)
                  horizon = [policy[:window_seconds], policy[:max_backoff_seconds]].max
                  seconds.is_a?(Integer) && seconds.between?(0, MAX_TIMESTAMP - horizon)
                end

                def snapshot(state:, scope:)
                  return unless state.is_a?(Hash)

                  case state.fetch(:version) { state['version'] }
                  when 1
                    row = normalize(value: state, keys: V1_FIELDS)
                    policy = Legion::Extensions::Agentic::Homeostasis::V1_IDLE_BUDGET
                  when 2
                    row = normalize(value: state, keys: V2_FIELDS)
                    policy = validated_policy(value: row[:policy]) if row
                  end
                  return unless row && policy && row[:version].is_a?(Integer) && row[:scope] == scope
                  return unless clock?(seconds: row[:at], policy: policy) && [true, false].include?(row[:leased])
                  return unless valid_debits?(row: row, policy: policy) && valid_cooldown?(row: row, policy: policy)

                  row.merge(policy: policy)
                end

                def valid_debits?(row:, policy:)
                  rows = row[:debits]
                  return false unless rows.is_a?(Array) && rows.size.between?(1, policy[:capacity])
                  return false unless rows.all? do |pair|
                    pair.is_a?(Array) && pair.size == 2 && clock?(seconds: pair.first, policy: policy) && token?(value: pair.last)
                  end
                  return false unless rows.uniq(&:last).size == rows.size && rows.each_cons(2).all? { |left, right| left.first <= right.first }

                  start = rows.last.first
                  return false if start - rows.first.first >= policy[:window_seconds]

                  row[:leased] ? row[:at] == start : row[:at].between?(start, start + policy[:lease_seconds] - 1)
                end

                def valid_cooldown?(row:, policy:)
                  return false unless row[:failures].is_a?(Integer) && row[:failures].between?(0, policy[:max_failures])
                  return false unless row[:delay].is_a?(Integer)
                  return row[:delay].zero? if row[:leased] || row[:failures].zero?

                  policy[:backoff_seconds].values.any? { |base| delay(base: base, failures: row[:failures], policy: policy) == row[:delay] }
                end

                def active_debits(saved:, now:, policy:)
                  return [] unless saved

                  saved[:debits].filter_map do |at, id|
                    [at, id.dup.freeze] if at > now - policy[:window_seconds]
                  end
                end

                def availability(event:, state:, saved:, now:, active:, policy:, remaining:)
                  return result(reason: :invalid_event, state: state, remaining: remaining) unless %w[check reserve].include?(event.to_s)

                  reason, retry_at = gate(saved: saved, now: now, active: active, policy: policy)
                  return result(reason: reason, state: state, retry_at: retry_at, remaining: remaining) if reason

                  result(allowed: true, reason: :ready, state: state, remaining: remaining) if event.to_s == 'check'
                end

                def reserve(scope:, attempt_id:, state:, saved:, now:, active:, policy:, remaining:)
                  return result(reason: :invalid_attempt, state: state, remaining: remaining) unless token?(value: attempt_id)
                  return result(reason: :duplicate, state: state, remaining: remaining) if active.any? { |_at, id| id == attempt_id }

                  debits = active + [[now, attempt_id.dup.freeze]]
                  failures = saved ? [saved[:failures], policy[:max_failures]].min : 0
                  next_state = { version: 2, scope: scope.dup.freeze, at: now, debits: debits, leased: true, failures: failures, delay: 0, policy: policy }
                  result(allowed: true, reason: :reserved, state: next_state, retry_at: now + policy[:lease_seconds], remaining: remaining - 1)
                end

                def gate(saved:, now:, active:, policy:)
                  return unless saved

                  deadlines = {
                    budget_exhausted: budget_reset(active: active, policy: policy),
                    in_flight:        saved[:leased] && (saved[:at] + saved[:policy][:lease_seconds]),
                    backoff:          saved[:at] + saved[:delay]
                  }
                  deadlines.select { |_kind, at| at && at > now }.max_by(&:last)
                end

                def budget_reset(active:, policy:)
                  # A lower capacity can leave more than one excess debit.
                  cutoff = active[-policy[:capacity]]
                  cutoff.first + policy[:window_seconds] if cutoff
                end

                def finish(attempt_id:, outcome:, state:, saved:, now:, active:, policy:, remaining:)
                  live = saved && saved[:leased] && saved[:debits].last.last == attempt_id && now < saved[:at] + policy[:lease_seconds]
                  return result(reason: :stale, state: state, remaining: remaining) unless live

                  key = OUTCOMES.find { |name| name.to_s == outcome.to_s }
                  return result(reason: :invalid_outcome, state: state, remaining: remaining) unless key || outcome.to_s == 'success'

                  failures = key ? [saved[:failures] + 1, policy[:max_failures]].min : 0
                  wait = key ? delay(base: policy[:backoff_seconds][key], failures: failures, policy: policy) : 0
                  next_state = saved.merge(version: 2, scope: saved[:scope].dup.freeze, at: now, debits: active, leased: false, failures: failures, delay: wait)
                  retry_at = [budget_reset(active: active, policy: policy), (now + wait if wait.positive?)].compact.max
                  result(allowed: true, reason: :finished, state: next_state, retry_at: retry_at, remaining: remaining)
                end

                def delay(base:, failures:, policy:)
                  maximum = policy[:max_backoff_seconds]
                  # A delay at or beyond the ceiling never needs a larger exponent.
                  exponent = [failures - 1, maximum.bit_length].min
                  [base * (2**exponent), maximum].min
                end

                def result(reason:, state:, allowed: false, retry_at: nil, remaining: 0)
                  { allowed: allowed, state: state, reason: reason, retry_at: retry_at, remaining: remaining }
                end
              end
            end
          end
        end
      end
    end
  end
end
