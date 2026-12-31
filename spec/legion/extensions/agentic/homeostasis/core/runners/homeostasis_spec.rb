# frozen_string_literal: true

require 'open3'
require 'rbconfig'

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis do
  let(:client) { Legion::Extensions::Agentic::Homeostasis::Core::Client.new }

  let(:tick_results) do
    {
      emotional_evaluation:       { arousal: 0.8, magnitude: 0.7 },
      working_memory_integration: { curiosity_intensity: 0.9 },
      elapsed:                    3.5,
      budget:                     5.0,
      memory_consolidation:       { total: 100, pruned: 20 },
      prediction_engine:          { accuracy: 0.65 },
      post_tick_reflection:       { cognitive_health: 0.7 },
      sensory_processing:         { total_signals: 10, passed: 5 }
    }
  end

  it 'reports successful completion for the regulation and status operations' do
    results = [client.regulate(tick_results: tick_results), client.modulation_for(subsystem: :cognitive_load),
               client.allostatic_status, client.regulation_overview, client.homeostasis_stats]
    expect(results).to all(include(success: true))
  end

  describe '#regulate' do
    it 'loads the regulator and load model when required without an extension client' do
      output, status = Open3.capture2e(RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
        require 'legion/extensions/agentic/homeostasis/core/runners/homeostasis'
        runner = Object.new.extend(Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis)
        result = runner.regulate(tick_results: { elapsed: 9, budget: 10 })
        abort unless result[:signals][:cognitive_load][:type] == :dampen
      RUBY
      expect(status).to be_success, output
    end

    it 'returns regulation signals' do
      result = client.regulate(tick_results: tick_results)
      expect(result).to have_key(:signals)
      expect(result[:signals]).not_to be_empty
    end

    it 'returns regulation health' do
      result = client.regulate(tick_results: tick_results)
      expect(result[:regulation_health]).to be_a(Numeric)
      expect(result[:regulation_health]).to be_between(0.0, 1.0)
    end

    it 'tracks allostatic load' do
      result = client.regulate(tick_results: tick_results)
      expect(result[:allostatic_load]).to be_a(Numeric)
    end

    it 'reports worst deviation' do
      result = client.regulate(tick_results: tick_results)
      expect(result).to have_key(:worst_deviation)
    end

    it 'dampens high arousal' do
      result = client.regulate(tick_results: tick_results)
      arousal_signal = result[:signals][:emotional_arousal]
      expect(arousal_signal).not_to be_nil
      expect(arousal_signal[:type]).to eq(:dampen)
    end

    it 'dampens high curiosity' do
      result = client.regulate(tick_results: tick_results)
      curiosity_signal = result[:signals][:curiosity_intensity]
      expect(curiosity_signal).not_to be_nil
      expect(curiosity_signal[:type]).to eq(:dampen)
    end

    it 'handles empty tick results' do
      result = client.regulate(tick_results: {})
      expect(result[:signals]).to be_empty
    end

    it 'does not replay stale regulation or clear modulation when no observations arrive' do
      client.regulate(tick_results: { emotional_evaluation: { arousal: 1.0 } })
      before = client.regulation_overview
      modulation = client.modulation_for(subsystem: :emotional_arousal)

      3.times do
        result = client.regulate(tick_results: {})
        expect(result[:signals]).to be_empty
        expect(result[:subsystems_regulated]).to eq(0)
      end

      expect(client.homeostasis_stats[:regulation_count]).to eq(1)
      expect(client.regulation_overview).to eq(before)
      expect(client.modulation_for(subsystem: :emotional_arousal)).to eq(modulation)
    end

    it 'calculates fractional cognitive load from integer timing measurements' do
      result = client.regulate(tick_results: { elapsed: 9, budget: 10 })

      expect(result[:signals][:cognitive_load][:type]).to eq(:dampen)
      expect(client.modulation_for(subsystem: :cognitive_load)[:setpoint][:current_value]).to eq(0.9)
    end

    it 'does not manufacture recovery from six unmeasured setpoints or charge a stale deviation' do
      5.times { client.regulate(tick_results: { elapsed: 5, budget: 5 }) }
      expect(client.homeostasis_stats).to include(subsystems_measured: 1, subsystems_deviating: 1, regulation_health: 0.0)
      expect(client.allostatic_status[:load]).to be_within(1e-9).of(0.5)
      expect(client.regulate(tick_results: {})).to include(regulation_health: nil, health_label: :unknown, worst_deviation: nil)
      expect(client.allostatic_status[:history_size]).to eq(5)
      next_tick = client.regulate(tick_results: { emotional_evaluation: { arousal: 0.4 } })
      expect(next_tick[:allostatic_load]).to be_within(1e-9).of(0.48)
      expect(next_tick[:regulation_health]).to eq(1.0)
    end

    it 'recovers after cheap ticks without making short work the new budget' do
      5.times { client.regulate(tick_results: { elapsed: 5, budget: 5 }) }
      target = client.regulator.setpoints.fetch(:cognitive_load).target
      cheap = client.regulate(tick_results: { elapsed: 0.2, budget: 5.0 })
      expect(cheap).to include(regulation_health: 1.0, health_label: :stable)
      expect(cheap.dig(:signals, :cognitive_load)).to include(type: :amplify, within_tolerance: true)
      expect(cheap[:allostatic_load]).to be_within(1e-9).of(0.48)
      30.times { client.regulate(tick_results: { elapsed: 0, budget: 5 }) }
      expect(client.allostatic_status[:load]).to eq(0.0)
      expect(client.regulator.setpoints.fetch(:cognitive_load).target).to eq(target)
    end

    it 'keeps prior health separate from measured trust changes' do
      result = client.regulate(tick_results: { previous_cognitive_health: 0.35, post_tick_reflection: { cognitive_health: 0.2 } })
      expect(result).to include(previous_cognitive_health: 0.35, signals: {})
      [-0.9, 0.9].each do |drift|
        signal = client.regulate(tick_results: { social_cognition: { trust_drift: drift } })
        expect(signal.dig(:signals, :trust_stability, :type)).to eq(:amplify)
      end
      expect(client.regulate(tick_results: { social_cognition: { trust_drift: 0.0 } }).dig(:signals, :trust_stability, :type)).to eq(:dampen)
    end

    it 'requires explicit pruning counts and ignores stale or failed observations' do
      rows = [{ total: 8 }, { total: 8, pruned: 0, deferred: true }, { total: 8, pruned: 1, status: :failed }]
      rows.each do |row|
        tick = { memory_consolidation: row, previous_cognitive_health: Float::NAN, social_cognition: { trust_drift: 2 } }
        expect(client.regulate(tick_results: tick)).to include(previous_cognitive_health: nil, signals: {})
      end
      valid = client.regulate(tick_results: { memory_consolidation: { total: 8, pruned: 0 } })
      expect(valid[:signals]).to have_key(:memory_health)
    end

    it 'regulates on measured rolling accuracy even when the prediction was highly confident' do
      result = client.regulate(tick_results: { prediction_engine: { confidence: 0.98, rolling_accuracy: 0.10 } })
      expect(result.dig(:signals, :prediction_accuracy, :type)).to eq(:amplify)
      expect(client.modulation_for(subsystem: :prediction_accuracy).dig(:setpoint, :current_value)).to eq(0.10)
    end

    it 'accepts observed zero accuracy and gives it precedence over the rolling value' do
      client.regulate(tick_results: { prediction_engine: { accuracy: 0.0, total_outcomes: 3, rolling_accuracy: 0.9 } })
      expect(client.modulation_for(subsystem: :prediction_accuracy).dig(:setpoint, :current_value)).to eq(0.0)
    end

    it 'ignores unsupported, unmeasured, failed or nonfinite predictions and invalid timings' do
      predictions = [
        { confidence: 0.98 }, { rolling_accuracy: 0.0, resolved: [] }, { total_outcomes: 0, accuracy: 0.0 },
        { status: :failed, accuracy: 0.5 }, { skipped: true, rolling_accuracy: 0.8 }, { meaningful: false, accuracy: 1 },
        { accuracy: Float::NAN }, { accuracy: 1.01 }, { rolling_accuracy: '0.5' }
      ]
      predictions.each do |prediction|
        tick = { prediction_engine: prediction, elapsed: Float::NAN, budget: 10 }
        expect(client.regulate(tick_results: tick)[:signals]).to be_empty
      end
      expect(client.homeostasis_stats[:regulation_count]).to be_zero
    end

    it 'ignores failed phases and invalid values without discarding measured zeroes' do
      result = client.regulate(tick_results: {
                                 emotional_evaluation:       { status: :failed, arousal: 0.9 },
                                 working_memory_integration: { intensity: Float::NAN },
                                 memory_consolidation:       { total: 3, pruned: 'unknown' },
                                 post_tick_reflection:       { meaningful: false, cognitive_health: 0.9 },
                                 sensory_processing:         { spotlight: [], background: 1 },
                                 prediction_engine:          { accuracy: 0.0 }
                               })
      expect(result[:signals].keys).to eq([:prediction_accuracy])
      expect(result[:signals][:prediction_accuracy][:type]).to eq(:amplify)
    end

    it 'uses measured attention counts and ignores an empty total' do
      tick = { sensory_processing: { spotlight: 1, peripheral: 1, background: 3, dropped: 5 } }
      expect(client.regulate(tick_results: tick)[:signals][:attention_breadth][:type]).to eq(:amplify)
      expect(client.regulate(tick_results: { sensory_processing: { spotlight: 0, dropped: 0 } })[:signals]).to be_empty
    end

    it 'does not adapt an unmeasured subsystem using a past error' do
      client.regulate(tick_results: { emotional_evaluation: { arousal: 0.5 } })
      point = client.regulator.setpoints[:emotional_arousal]
      expect(point.target).to be_within(1e-9).of(0.405)
      client.regulate(tick_results: { elapsed: 6, budget: 10 })
      expect(point.target).to be_within(1e-9).of(0.405)
    end

    it 'accumulates allostatic load over repeated regulation' do
      3.times { client.regulate(tick_results: tick_results) }
      result = client.regulate(tick_results: tick_results)
      expect(result[:allostatic_load]).to be > 0.0
    end
  end

  describe 'live regulation settings' do
    def with_regulation(**policy, &)
      Legion::Settings.with_overlay({ extensions: { agentic: { homeostasis: { regulation: policy } } } }, &)
    end

    it 'reads the nested extension policy for each measured tick and never mutates the supplied overrides' do
      configured = { regulation: { gains: { prediction_accuracy: 0.25 } } }
      extensions = { agentic: { homeostasis: configured }, homeostasis: { regulation: { gains: { prediction_accuracy: 0.99 } } } }
      runner = Object.new.extend(Legion::Extensions::Agentic::Homeostasis::Core::Runners::Homeostasis)
      tick = { elapsed: 9, budget: 10, prediction_engine: { accuracy: 0.1, confidence: 0.99 } }
      first = Legion::Settings.with_overlay(extensions: extensions) { runner.regulate(tick_results: tick) }
      expect(first.dig(:signals, :prediction_accuracy, :direction)).to be_within(1e-9).of(0.125)
      expect(first.dig(:signals, :cognitive_load, :direction)).to be_within(1e-9).of(-0.12)
      configured[:regulation][:gains][:prediction_accuracy] = 0.8
      second = Legion::Settings.with_overlay(extensions: extensions) { runner.regulate(tick_results: tick) }
      expect(second.dig(:signals, :prediction_accuracy, :direction)).to be_within(1e-9).of(0.4)
      expect(configured).to eq(regulation: { gains: { prediction_accuracy: 0.8 } })
      expect(runner.regulate(tick_results: { prediction_engine: { confidence: 0.01 } })[:signals]).to be_empty
    end

    it 'keeps learned targets through unrelated edits and applies target changes on the next measured tick' do
      tick = { emotional_evaluation: { arousal: 0.5 } }
      client.regulate(tick_results: tick)
      point = client.regulator.setpoints.fetch(:emotional_arousal)
      expect(point.target).to be_within(1e-9).of(0.405)
      with_regulation(gains: { emotional_arousal: 0.5 }, adaptation_alpha: 0.0) do
        result = client.regulate(tick_results: tick)
        expect(result.dig(:signals, :emotional_arousal, :direction)).to be_within(1e-9).of(-0.0475)
        expect(point.target).to be_within(1e-9).of(0.405)
      end
      before = client.regulation_overview
      with_regulation(setpoints: { emotional_arousal: { target: 0.7, tolerance: 0.05 } }) do
        expect(client.regulate(tick_results: {})[:signals]).to be_empty
        expect(client.regulation_overview).to eq(before)
        result = client.regulate(tick_results: tick)
        expect(result.dig(:signals, :emotional_arousal)).to include(type: :amplify, within_tolerance: false)
        expect(point.target).to eq(0.7)
        expect(point.tolerance).to eq(0.05)
        expect(point.history.size).to eq(3)
      end
      expect(client.regulate(tick_results: tick).dig(:signals, :emotional_arousal, :type)).to eq(:dampen)
      expect(point.target).to be_within(1e-9).of(0.405)
    end

    it 'honors zero gain, the correction deadband, the hold threshold and narrower modulation bounds' do
      tick = { elapsed: 9, budget: 10, prediction_engine: { accuracy: 0.1 } }
      with_regulation(gains: { cognitive_load: 0.0 }, max_amplify: 0.04) do
        result = client.regulate(tick_results: tick)
        expect(result.dig(:signals, :cognitive_load)).to include(type: :hold, magnitude: 0.0)
        expect(result.dig(:signals, :prediction_accuracy)).to include(type: :amplify, direction: 0.04)
      end
      with_regulation(max_dampen: -0.03, signal_threshold: 0.04) do
        result = client.regulate(tick_results: tick)
        expect(result.dig(:signals, :cognitive_load)).to include(type: :hold, direction: -0.03)
      end
      with_regulation(deadband_ratio: 0.75) do
        result = client.regulate(tick_results: { elapsed: 7, budget: 10 })
        expect(result.dig(:signals, :cognitive_load)).to include(type: :hold, direction: 0.0)
      end
    end

    it 'applies the same tick policy to health, allostatic load, peak and bounded histories' do
      tick = { elapsed: 9, budget: 10, prediction_engine: { accuracy: 0.1 } }
      with_regulation(max_deviation: 1.0, health: { stable: 0.7 }, history_limit: 2,
                      allostatic: { healthy: 0.1, elevated: 0.2, critical: 0.3, decay_rate: 0.01, accumulation: 0.2, history_limit: 1 }) do
        first = client.regulate(tick_results: tick)
        expect(first).to include(health_label: :critical, allostatic_class: :critical)
        expect(first[:allostatic_load]).to be_within(1e-9).of(0.4)
        expect(first.dig(:worst_deviation, :deviation_ratio)).to eq(1.0)
        2.times { client.regulate(tick_results: tick) }
        expect(client.regulator.setpoints[:prediction_accuracy].history.size).to eq(2)
        expect(client.allostatic_status).to include(peak_load: 1.0, history_size: 1)
      end
      result = client.regulate(tick_results: { elapsed: 6, budget: 10, prediction_engine: { accuracy: 0.6 } })
      expect(result[:allostatic_load]).to be_within(1e-9).of(0.96)
      expect(client.allostatic_status[:peak_load]).to eq(1.0)
    end

    it 'retains subsystem order when a partial override restates the defaults' do
      original = client.regulate(tick_results: {})
      with_regulation(setpoints: { cognitive_load: { target: 0.6 } }) do
        fresh = Legion::Extensions::Agentic::Homeostasis::Core::Client.new
        expect(fresh.regulate(tick_results: {})).to eq(original)
      end
    end

    it 'keeps injected regulator adapters compatible with the original setpoints interface' do
      point = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Setpoint.new(name: :sample, target: 0.5, tolerance: 0.25)
      point.update(1.0)
      injected = Struct.new(:setpoints).new({ sample: point })
      tracker = Legion::Extensions::Agentic::Homeostasis::Core::Helpers::AllostaticLoad.new
      with_regulation(allostatic: { accumulation: 0.2 }) do
        expect(tracker.update(injected)).to be_within(1e-9).of(0.4)
      end
    end

    it 'rejects unsupported names, unsafe limits and unordered thresholds before changing state' do
      client.regulate(tick_results: tick_results)
      previous = client.regulation_overview
      invalid = [nil, false, { unknown: true }, { gains: { extra: 0.4 } }, { gains: { prediction_accuracy: Float::NAN } },
                 { setpoints: { cognitive_load: { tolerance: 0 } } }, { setpoints: { cognitive_load: { target: 1.1 } } },
                 { setpoints: { memory_health: nil } }, { health: { strained: 0.6 } }, { adaptation_alpha: -1 },
                 { max_amplify: 0.51 }, { max_dampen: -0.51 }, { max_deviation: 0 }, { history_limit: 101 },
                 { signal_threshold: '0.1' }, { deadband_ratio: Float::INFINITY }, { allostatic: { history_limit: 201 } },
                 { allostatic: { critical: 0.5 } }, { allostatic: { accumulation: -1 } }]
      invalid.each do |value|
        Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { regulation: value } } }) do
          expect { client.regulate(tick_results: tick_results) }.to raise_error(ArgumentError, /regulation/)
          expect(client.regulation_overview).to eq(previous)
        end
      end
    end
  end

  describe '#modulation_for' do
    before { client.regulate(tick_results: tick_results) }

    it 'returns signal for known subsystem' do
      result = client.modulation_for(subsystem: :emotional_arousal)
      expect(result[:subsystem]).to eq(:emotional_arousal)
      expect(result[:signal]).to have_key(:type)
    end

    it 'returns hold signal for unregulated subsystem' do
      result = client.modulation_for(subsystem: :nonexistent)
      expect(result[:signal][:type]).to eq(:hold)
    end

    it 'includes setpoint info' do
      result = client.modulation_for(subsystem: :emotional_arousal)
      expect(result[:setpoint]).to include(:target, :tolerance)
    end
  end

  describe '#allostatic_status' do
    it 'returns load classification' do
      result = client.allostatic_status
      expect(result[:classification]).to eq(:healthy)
    end

    it 'reports peak load' do
      client.regulate(tick_results: tick_results)
      result = client.allostatic_status
      expect(result).to have_key(:peak_load)
    end
  end

  describe '#regulation_overview' do
    it 'returns comprehensive state' do
      client.regulate(tick_results: tick_results)
      result = client.regulation_overview
      expect(result).to include(:health, :health_label, :allostatic_load, :setpoints, :signals)
    end
  end

  describe '#homeostasis_stats' do
    it 'returns stats summary' do
      client.regulate(tick_results: tick_results)
      result = client.homeostasis_stats
      expect(result).to include(:regulation_count, :regulation_health, :allostatic_load,
                                :subsystems_tracked, :subsystems_deviating)
      expect(result[:regulation_count]).to eq(1)
    end
  end
end
