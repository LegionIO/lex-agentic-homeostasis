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

    it 'accumulates allostatic load over repeated regulation' do
      3.times { client.regulate(tick_results: tick_results) }
      result = client.regulate(tick_results: tick_results)
      expect(result[:allostatic_load]).to be > 0.0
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
