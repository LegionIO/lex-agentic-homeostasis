# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Homeostasis
        module Metabolism
          extend Legion::Logging::Helper

          # The caller persists the returned state atomically before doing work.
          # A crash consumes a slot and the lease expires without a second debit.
          def self.idle_budget(scope:, now:, state: nil, event: :reserve, attempt_id: nil, outcome: nil, **)
            Legion::Extensions::Agentic::Homeostasis::Metabolism::IdleBudget.new(scope: scope, state: state).apply(
              now: now, event: event, attempt_id: attempt_id, outcome: outcome
            )
          end

          def self.valid_idle_budget?(scope:, state:, **)
            Legion::Extensions::Agentic::Homeostasis::Metabolism::IdleBudget.new(scope: scope, state: state).valid?
          end

          class IdleBudget
            include Legion::Logging::Helper

            # These limits are part of the version 1 snapshot format. Validation
            # and replay must agree across restarts and between callers.
            CAPACITY = 6
            WINDOW = 300
            LEASE = 120
            MAX_FAILURES = 7
            MAX_BACKOFF = 900
            MAX_TIMESTAMP = 9_223_372_036_854_775_807
            BACKOFF = { 'busy' => 15, 'timeout' => 30, 'provider_missing' => 120, 'invalid_response' => 60, 'error' => 30 }.freeze
            TOKEN = /\A[0-9a-f]{64}\z/
            FIELDS = %i[version scope at debits leased failures delay].freeze

            def initialize(scope:, state:, **)
              @scope = scope
              @original = state
              @state = normalize(state)
            end

            def valid?(**)
              return false unless token?(@scope)
              return true if @original.nil?
              return false unless @state && @state[:version].eql?(1) && @state[:scope] == @scope
              return false unless clock?(@state[:at]) && [true, false].include?(@state[:leased])
              return false unless @state[:failures].is_a?(Integer) && @state[:failures].between?(0, MAX_FAILURES)
              return false unless @state[:delay].is_a?(Integer) && valid_debits?

              return @state[:delay].zero? if @state[:leased] || @state[:failures].zero?

              BACKOFF.values.any? { |base| delay(base, @state[:failures]) == @state[:delay] }
            end

            def apply(now:, event:, attempt_id:, outcome:, **)
              return result(false, :invalid_state) unless valid?
              return result(false, :invalid_time) unless clock?(now)
              return result(false, :clock_reversed, retry_at: @state[:at]) if @state && now < @state[:at]

              @now = now
              @active = Array(@state&.fetch(:debits)).filter_map { |at, id| [at, id.dup.freeze] if at > now - WINDOW }
              @remaining = CAPACITY - @active.size
              return finish(attempt_id, outcome) if event.to_s == 'finish'
              return result(false, :invalid_event) unless %w[check reserve].include?(event.to_s)

              reason, retry_at = gate
              return result(false, reason, retry_at: retry_at) if reason
              return result(true, :ready) if event.to_s == 'check'

              reserve(attempt_id)
            end

            private

            def reserve(attempt_id)
              return result(false, :invalid_attempt) unless token?(attempt_id)
              return result(false, :duplicate) if @active.any? { |_at, id| id == attempt_id }

              debits = @active + [[@now, attempt_id.dup.freeze]]
              next_state = { version: 1, scope: @scope.dup.freeze, at: @now, debits: debits, leased: true,
                             failures: @state ? @state[:failures] : 0, delay: 0 }
              result(true, :reserved, state: next_state, retry_at: @now + LEASE, remaining: @remaining - 1)
            end

            def normalize(state)
              return unless state.is_a?(Hash) && state.length == FIELDS.length
              return unless FIELDS.all? { |key| state.key?(key) || state.key?(key.to_s) }

              FIELDS.to_h { |key| [key, state.key?(key) ? state[key] : state[key.to_s]] }
            end

            def token?(value)
              value.is_a?(String) && value.bytesize == 64 && value.ascii_only? && TOKEN.match?(value)
            end

            def clock?(seconds)
              seconds.is_a?(Integer) && seconds.between?(0, MAX_TIMESTAMP - MAX_BACKOFF)
            end

            def valid_debits?
              rows = @state[:debits]
              return false unless rows.is_a?(Array) && rows.size.between?(1, CAPACITY)
              return false unless rows.all? { |pair| pair.is_a?(Array) && pair.size == 2 && clock?(pair.first) && token?(pair.last) }
              return false unless rows.uniq(&:last).size == rows.size && rows.each_cons(2).all? { |left, right| left.first <= right.first }

              start = rows.last.first
              return false if start - rows.first.first >= WINDOW

              @state[:leased] ? @state[:at] == start : @state[:at].between?(start, start + LEASE - 1)
            end

            def gate
              return [nil, nil] unless @state

              deadlines = { budget_exhausted: budget_reset, in_flight: @state[:leased] && (@state[:at] + LEASE),
                            backoff: @state[:at] + @state[:delay] }
              deadlines.select { |_kind, at| at && at > @now }.max_by(&:last)
            end

            def budget_reset
              @active.first.first + WINDOW if @remaining.zero?
            end

            def finish(attempt_id, outcome)
              return result(false, :stale) unless @state&.fetch(:leased) && @state[:debits].last.last == attempt_id && @now < @state[:at] + LEASE

              base = BACKOFF[outcome.to_s]
              return result(false, :invalid_outcome) unless base || outcome.to_s == 'success'

              failures = base ? [@state[:failures] + 1, MAX_FAILURES].min : 0
              wait = base ? delay(base, failures) : 0
              next_state = @state.merge(scope: @scope.dup.freeze, at: @now, debits: @active, leased: false, failures: failures, delay: wait)
              retry_at = [budget_reset, (wait.positive? ? @now + wait : nil)].compact.max
              result(true, :finished, state: next_state, retry_at: retry_at)
            end

            def delay(base, failures)
              [base * (2**(failures - 1)), MAX_BACKOFF].min
            end

            def result(allowed, reason, state: @original, retry_at: nil, remaining: @remaining || 0)
              { allowed: allowed, state: state, reason: reason, retry_at: retry_at, remaining: remaining }
            end
          end
        end
      end
    end
  end
end
