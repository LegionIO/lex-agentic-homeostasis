# frozen_string_literal: true

require 'legion/extensions/agentic/homeostasis/metabolism/helpers/idle_budget'

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Metabolism::Helpers::IdleBudget do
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

  it 'exposes stateless helper operations without registering methods on Metabolism' do
    expect(described_class).to be_instance_of(Module)
    expect(described_class.singleton_methods(false)).to contain_exactly(:idle_budget, :valid_idle_budget?)
    expect(Legion::Extensions::Agentic::Homeostasis::Metabolism).not_to respond_to(:idle_budget)
    expect(Legion::Extensions::Agentic::Homeostasis::Metabolism).not_to respond_to(:valid_idle_budget?)
    expect(Legion::Extensions::Agentic::Homeostasis::Metabolism.const_defined?(:IdleBudget, false)).to be(false)
  end

  describe 'deployment settings and snapshot compatibility' do
    let(:homeostasis) { {} }

    around do |example|
      previous = Legion::Settings[:extensions][:agentic]
      Legion::Settings[:extensions][:agentic] = { homeostasis: homeostasis }
      example.run
    ensure
      if previous.nil?
        Legion::Settings[:extensions].delete(:agentic)
      else
        Legion::Settings[:extensions][:agentic] = previous
      end
    end

    it 'applies partial settings without modifying the operator configuration or changing default snapshots' do
      defaults = Legion::Extensions::Agentic::Homeostasis.default_settings
      defaults[:idle_budget][:backoff_seconds][:busy] = 101
      expect(Legion::Extensions::Agentic::Homeostasis.default_settings.dig(:idle_budget, :backoff_seconds, :busy)).to eq(15)
      policy = { capacity: 2, lease_seconds: 20, window_seconds: 60, backoff_seconds: { busy: 8 } }
      homeostasis[:idle_budget] = policy
      first = call
      expect(first).to include(allowed: true, remaining: 1, retry_at: 120)
      expect(first[:state].dig(:policy, :backoff_seconds, :timeout)).to eq(30)
      policy[:backoff_seconds][:busy] = 2
      failed = call(state: restored(state: first[:state]), event: :finish, outcome: :busy)
      expect(failed).to include(allowed: true, retry_at: 108)
      expect(policy[:backoff_seconds]).to eq(busy: 2)
      second = call(state: failed[:state], attempt_id: 'b' * 64, now: 108)
      expect(second).to include(allowed: true, remaining: 0, retry_at: 128)
      expect(call(state: second[:state], event: :check, now: 128)).to include(allowed: false, retry_at: 160)
    end

    it 'settles a live lease on its original terms and applies current limits to the next reservation' do
      homeostasis[:idle_budget] = { lease_seconds: 210, window_seconds: 600, backoff_seconds: { busy: 5 } }
      first = call
      homeostasis[:idle_budget] = { lease_seconds: 10, window_seconds: 30, backoff_seconds: { busy: 2 } }
      lease = restored(state: first[:state])
      expect(call(state: lease, event: :check, now: 270)).to include(allowed: false, reason: :in_flight, retry_at: 310)
      finished = call(state: lease, event: :finish, outcome: :busy, now: 280)
      expect(finished).to include(allowed: true, reason: :finished, retry_at: 285)
      history = restored(state: finished[:state])
      expect(call(state: history, now: 284)).to include(allowed: false, reason: :backoff, retry_at: 285)
      fresh = call(state: history, now: 285, attempt_id: 'b' * 64)
      expect(fresh).to include(allowed: true, retry_at: 295)
      homeostasis.clear
      expect(call(state: fresh[:state], event: :finish, outcome: :success, now: 295, attempt_id: 'b' * 64)).to include(reason: :stale)
    end

    it 'restores version 1 leases and failure history even after policy changes' do
      lease = { version: 1, scope: scope, at: 100, debits: [[100, token]], leased: true, failures: 4, delay: 0 }
      homeostasis[:idle_budget] = { capacity: 1, window_seconds: 60, lease_seconds: 30, max_failures: 2, max_backoff_seconds: 7 }
      expect(call(state: restored(state: lease), event: :check, now: 219)).to include(reason: :in_flight, retry_at: 220)
      finished = call(state: lease, event: :finish, now: 219, outcome: :provider_missing)
      expect(finished).to include(allowed: true, retry_at: 1119)
      expect(finished[:state]).to include(version: 2, failures: 5, delay: 900)
      prior = lease.merge(leased: false, at: 106, failures: 3, delay: 60)
      expect(call(state: restored(state: prior), now: 165)).to include(reason: :backoff, retry_at: 166)
      claimed = call(state: prior, now: 166, attempt_id: 'c' * 64)
      expect(claimed[:state]).to include(version: 2, failures: 2)
      expect(claimed).to include(allowed: true, retry_at: 196)
      expect(described_class.valid_idle_budget?(state: prior.merge(delay: 7), scope: scope)).to be(false)
    end

    it 'waits for enough old debits to expire after the limit drops' do
      state = nil
      [100, 110, 140, 150].each_with_index { |at, i| state = spend(state: state, now: at, attempt: i)[:state] }
      homeostasis[:idle_budget] = { capacity: 2, window_seconds: 120, lease_seconds: 25 }
      saved = restored(state: state)
      expect(call(state: saved, now: 151)).to include(allowed: false, remaining: 0, retry_at: 260)
      expect(call(state: saved, now: 259)).to include(allowed: false, remaining: 0, retry_at: 260)
      fresh = call(state: saved, now: 260)
      expect(fresh).to include(allowed: true, remaining: 0, retry_at: 285)
      expect(restored(state: fresh[:state])[:debits].map(&:first)).to eq([150, 260])
    end

    it 'allows a longer lookback and larger capacity and preserves that history after reverting' do
      homeostasis[:idle_budget] = { capacity: 7, window_seconds: 600 }
      state = nil
      [100, 110, 120, 130, 140, 150, 510].each_with_index { |at, i| state = spend(state: state, now: at, attempt: i)[:state] }
      homeostasis.clear
      expect(restored(state: state)[:debits].size).to eq(7)
      expect(call(state: state, now: 511, event: :check)).to include(allowed: true, remaining: 5)
    end

    it 'caps the failure streak and delay independently and verifies the saved delay' do
      homeostasis[:idle_budget] = { max_failures: 2, max_backoff_seconds: 19, backoff_seconds: { timeout: 12 } }
      state = nil
      now = 100
      [12, 19, 19].each_with_index do |wait, index|
        finished = spend(state: state, now: now, attempt: index, outcome: :timeout)
        expect(finished[:retry_at]).to eq(now + wait)
        state = restored(state: finished[:state])
        now += wait
      end
      expect(state[:failures]).to eq(2)
      expect(call(state: state.merge(delay: 17), now: now)).to include(allowed: false, reason: :invalid_state)
      expect(spend(state: state, now: now, attempt: 5)[:state]).to include(failures: 0, delay: 0)
    end

    it 'rejects invalid overrides without erasing history or preventing an outstanding settlement' do
      lease = call[:state]
      finished = call(state: lease, event: :finish, outcome: :success)[:state]
      invalid = [nil, false, [], { capacity: 0 }, { capacity: 1.5 }, { capacity: '6' }, { capacity: 2**63 },
                 { window_seconds: -1 }, { lease_seconds: 301 }, { max_failures: 0 }, { max_backoff_seconds: nil },
                 { backoff_seconds: [] }, { backoff_seconds: { timeout: 0 } }, { backoff_seconds: { typo: 10 } }, { bad_key: 10 }]
      invalid.each do |settings|
        homeostasis[:idle_budget] = settings
        expect(call(state: finished, event: :check)).to include(allowed: false, reason: :invalid_settings, state: finished)
        expect(call).to include(allowed: false, reason: :invalid_settings)
        expect(call(state: lease, event: :finish, outcome: :success)).to include(allowed: true, reason: :finished)
      end
    end

    it 'rejects malformed policy snapshots while honoring JSON string keys' do
      state = call[:state]
      policy = state[:policy]
      [state.except(:policy), state.merge(policy: nil), state.merge(policy: policy.merge(lease_seconds: 0)),
       state.merge(policy: policy.merge(backoff_seconds: {})), state.merge(policy: policy.merge('capacity' => 6))].each do |bad|
        expect(described_class.valid_idle_budget?(state: bad, scope: scope)).to be(false)
      end
      strings = policy.merge(backoff_seconds: policy[:backoff_seconds].transform_keys(&:to_s)).transform_keys(&:to_s)
      expect(described_class.valid_idle_budget?(state: state.merge(policy: strings).transform_keys(&:to_s), scope: scope)).to be(true)
    end

    it 'prevents retry timestamps from exceeding the persisted integer range' do
      homeostasis[:idle_budget] = { window_seconds: 1800 }
      now = (2**63) - 1800
      expect(call(now: now)).to include(allowed: false, reason: :invalid_time)
      expect(call(now: now - 1)).to include(allowed: true)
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
