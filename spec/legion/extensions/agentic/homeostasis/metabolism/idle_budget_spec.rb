# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/metabolism/idle_budget'

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Metabolism do
  let(:scope) { 'e' * 64 }
  let(:token) { 'a' * 64 }

  def call(state: nil, now: 100, event: :reserve, attempt_id: token, **)
    described_class.idle_budget(scope: scope, now: now, event: event, state: state, attempt_id: attempt_id, **)
  end

  def restored(state:, **)
    result = Legion::JSON.load(Legion::JSON.dump(state))
    expect(described_class.valid_idle_budget?(state: result, scope: scope)).to be(true)
    result
  end

  def spend(state:, now:, attempt:, outcome: :success, **)
    id = format('%064x', attempt)
    claimed = call(now: now, state: state, attempt_id: id)
    expect(claimed).to include(allowed: true, reason: :reserved, retry_at: now + 120)
    result = call(now: now, state: restored(state: claimed.fetch(:state)), event: :finish, attempt_id: id, outcome: outcome)
    expect(result).to include(allowed: true, reason: :finished)
    result
  end

  describe '.idle_budget' do
    it 'allows immediate plan, work and verification, then limits calls in a rolling five-minute window' do
      state = nil
      [100, 100, 100, 110, 120, 125].each_with_index do |now, i|
        result = spend(state: state, now: now, attempt: i)
        expect(result[:remaining]).to eq(5 - i)
        state = restored(state: result[:state])
      end
      expect(call(state: state, now: 399)).to include(allowed: false, reason: :budget_exhausted, retry_at: 400, remaining: 0, state: state)
      expect(call(state: state, now: 400)).to include(allowed: true, remaining: 2)
      expect(call(state: state, now: 410, event: :check)).to include(allowed: true, remaining: 4, state: state)
    end

    it 'charges a reservation immediately and permits only one in-flight operation per owner' do
      state = restored(state: call[:state])
      expect(call(now: 219, state: state, attempt_id: 'c' * 64)).to include(
        allowed: false, reason: :in_flight, retry_at: 220, remaining: 5, state: state
      )
      expect(call(now: 220, state: state, attempt_id: 'c' * 64)).to include(allowed: true, remaining: 4)
    end

    it 'cannot settle an expired or mismatched attempt, or let an old result complete a replacement' do
      state = restored(state: call[:state])
      stale = { allowed: false, reason: :stale, state: state }
      expect(call(state: state, event: :finish, outcome: :success, attempt_id: 'b' * 64)).to include(stale)
      expect(call(state: state, event: :finish, outcome: :success, now: 220)).to include(stale)
      replacement = restored(state: call(state: state, now: 220, attempt_id: 'b' * 64)[:state])
      expect(call(state: replacement, event: :finish, outcome: :success, now: 221)).to include(stale.merge(state: replacement))
      expect(call(state: replacement, event: :check, now: 221)).to include(allowed: false, retry_at: 340)
    end

    it 'rejects duplicate reservations and duplicate receipts after a restart' do
      state = restored(state: call(state: call[:state], event: :finish, outcome: :success)[:state])
      expect(call(state: state)).to include(allowed: false, state: state, reason: :duplicate)
      expect(call(state: state, event: :finish, outcome: :timeout)).to include(allowed: false, reason: :stale, state: state)
      expect(call(event: :finish, outcome: :busy)).to include(allowed: false, reason: :stale, state: nil)
    end

    it 'defers on actual provider errors without spending another slot during the cooldown' do
      { busy: 15, timeout: 30, provider_missing: 120, invalid_response: 60, error: 30 }.each do |outcome, seconds|
        result = spend(state: nil, now: 100, attempt: 1, outcome: outcome)
        state = restored(state: result[:state])
        expect(result).to include(remaining: 5, retry_at: 100 + seconds)
        expect(call(state: state, now: 99 + seconds)).to include(allowed: false, reason: :backoff, state: state)
        expect(call(state: state, now: 100 + seconds)).to include(allowed: true, remaining: 4)
      end
    end

    it 'increases the delay to a ceiling and clears the failure streak only on success' do
      state = nil
      now = 100
      [120, 240, 480, 900, 900, 900, 900, 900].each_with_index do |seconds, i|
        result = spend(state: state, now: now, attempt: i, outcome: :provider_missing)
        expect(result[:retry_at]).to eq(now + seconds)
        state = restored(state: result[:state])
        now = result[:retry_at]
      end
      state = spend(state: state, now: now, attempt: 10)[:state]
      expect(spend(state: state, now: now, attempt: 11, outcome: :busy)[:retry_at]).to eq(now + 15)
    end

    it 'uses the more restrictive of the exhausted budget and failure cooldown' do
      state = nil
      5.times { |i| state = spend(state: state, now: 100, attempt: i)[:state] }
      failure = spend(state: state, now: 101, attempt: 5, outcome: :timeout)
      expect(failure[:retry_at]).to eq(400)
      expect(call(state: failure[:state], now: 131)).to include(allowed: false, retry_at: 400)
      late_failure = spend(state: state, now: 395, attempt: 6, outcome: :timeout)
      expect(late_failure[:retry_at]).to eq(425)
      expect(call(state: late_failure[:state], now: 400)).to include(allowed: false, retry_at: 425)
    end

    it 'does not regain budget on backwards clocks, corrupt persistence or scope changes' do
      state = restored(state: spend(state: nil, now: 500, attempt: 1)[:state])
      expect(call(state: state, now: 100)).to include(allowed: false, reason: :clock_reversed, state: state)
      expect(call(state: state, scope: 'd' * 64, now: 501)).to include(allowed: false, reason: :invalid_state, state: state)
      expect(call(state: state.merge(version: 42), now: 502)).to include(allowed: false, reason: :invalid_state)
      expect(call(state: nil, scope: 'd' * 64, now: 501)).to include(allowed: true, remaining: 5)
    end

    it 'rejects invalid operations and clocks without mutating evidence or releasing an attempt' do
      expect(call(event: :check)).to include(allowed: true, state: nil, remaining: 6)
      expect(call(attempt_id: 'raw text')[:reason]).to eq(:invalid_attempt)
      expect(call(event: :other)[:reason]).to eq(:invalid_event)
      [-1, 2**63, nil, Float::NAN, 100.0].each { |now| expect(call(now: now)[:reason]).to eq(:invalid_time) }
      state = call[:state].freeze
      expect(call(state: state, event: :finish, outcome: :invalid)).to include(allowed: false, reason: :invalid_outcome, state: state)
      expect(call(state: state, event: :finish, outcome: :success)[:allowed]).to be(true)
      expect(state[:leased]).to be(true)
    end
  end

  describe '.valid_idle_budget?' do
    it 'allows nil or a matching JSON snapshot, never another owner or an invalid scope' do
      state = call[:state]
      expect(described_class.valid_idle_budget?(state: nil, scope: scope)).to be(true)
      expect(described_class.valid_idle_budget?(state: state.transform_keys(&:to_s), scope: scope)).to be(true)
      expect(described_class.valid_idle_budget?(state: state, scope: 'd' * 64)).to be(false)
      expect(described_class.valid_idle_budget?(state: nil, scope: 'person name')).to be(false)
    end

    it 'rejects invalid shape, duplicated IDs, unordered debits and fabricated cooldowns' do
      state = call[:state]
      invalid = [
        {}, [], false, state.merge(extraneous: true), state.merge(version: 1.0), state.merge(at: -1),
        state.merge(leased: 'true'), state.merge(failures: 8), state.merge(delay: 45), state.merge(leased: false, failures: 1),
        state.merge(debits: []), state.merge(debits: [[100, 'bad']]), state.merge(debits: [[101, token]]),
        state.merge(debits: [[100, token], [100, token]]), state.merge(debits: [[101, 'b' * 64], [100, token]]),
        state.merge(debits: Array.new(7) { |i| [100, format('%064x', i)] })
      ]
      invalid.each { |row| expect(described_class.valid_idle_budget?(state: row, scope: scope)).to be(false) }
    end
  end
end
