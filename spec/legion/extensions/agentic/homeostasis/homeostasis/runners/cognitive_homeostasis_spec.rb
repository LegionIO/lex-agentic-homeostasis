# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Homeostasis::Runners::CognitiveHomeostasis do
  subject(:runner) { Object.new.extend(described_class) }

  describe '#create_cognitive_variable' do
    it 'returns success with variable data' do
      result = runner.create_cognitive_variable(name: 'attention')
      expect(result[:success]).to be true
      expect(result[:name]).to eq('attention')
      expect(result[:id]).to match(/\A[0-9a-f-]{36}\z/)
    end
  end

  it 'rejects an unknown category without creating a variable' do
    expect(runner.create_cognitive_variable(name: 'bad', category: :unknown)).to include(success: false, error: 'unknown variable category')
    expect(runner.cognitive_homeostasis_stats[:total_variables]).to be_zero
  end

  it 'uses gem-level variable settings on the runner and preserves explicit parameters' do
    variables = { setpoint: 0.7, tolerance: 0.04, correction_rate: 0.02, drift_rate: 0 }
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: variables } } }) do
      configured = runner.create_cognitive_variable(name: 'a', initial_value: 0.9)
      expect(configured).to include(setpoint: 0.7, tolerance: 0.04, correction_rate: 0.02)
      manual = runner.create_cognitive_variable(name: 'b', setpoint: 0.0, tolerance: 0.0, correction_rate: 0.1)
      expect(manual).to include(setpoint: 0.0, tolerance: 0.0, correction_rate: 0.1)
      expect(runner.drift_all_variables).to include(success: true, drifted: 2)
      expect(runner.correct_variable(variable_id: configured[:id])).to include(current_value: 0.88)
    end
    expect(runner.create_cognitive_variable(name: 'c')).to include(setpoint: 0.5, tolerance: 0.15, correction_rate: 0.08)
  end

  it 'honors a lower capacity on the next creation, evicting the least balanced variables first' do
    [0.5, 0.8, 0.9, 1.0].each { |value| runner.create_cognitive_variable(name: value.to_s, initial_value: value) }
    variables = { max_variables: 2, category: 'attention' }
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: variables } } }) do
      expect(runner.create_cognitive_variable(name: 'new')).to include(success: true, category: :attention)
      expect(runner.most_deviated_report[:variables].map { |item| item[:name] }).to contain_exactly('0.5', 'new')
    end
    runner.create_cognitive_variable(name: 'another')
    expect(runner.cognitive_homeostasis_stats[:total_variables]).to eq(3)
  end

  it 'allows zero capacity to pause admissions without deleting state' do
    runner.create_cognitive_variable(name: 'existing')
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: { max_variables: 0 } } } }) do
      expect(runner.create_cognitive_variable(name: 'paused')).to include(success: false, error: 'variable capacity disabled')
      expect(runner.most_deviated_report[:variables].map { |item| item[:name] }).to eq(['existing'])
    end
  end

  it 'rejects invalid bounds before evicting an existing variable' do
    runner.create_cognitive_variable(name: 'original')
    variables = { max_variables: 1, min_correction: 0.2, max_correction: 0.1 }
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: variables } } }) do
      expect { runner.create_cognitive_variable(name: 'invalid') }.to raise_error(ArgumentError, /correction bounds/)
    end
    expect(runner.most_deviated_report[:variables].map { |item| item[:name] }).to eq(['original'])
  end

  it 'applies correction bounds to existing variables and leaves zero rates disabled' do
    id = runner.create_cognitive_variable(name: 'a', initial_value: 1.0, tolerance: 0, correction_rate: 0.2)[:id]
    paused = runner.create_cognitive_variable(name: 'b', initial_value: 1.0, correction_rate: 0.0)[:id]
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: { max_correction: 0.0 } } } }) do
      expect(runner.update_cognitive_homeostasis[:corrected]).to be_zero
      expect(runner.correct_variable(variable_id: id)).to include(current_value: 1.0, correction_count: 0)
    end
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: { max_correction: 0.04 } } } }) do
      expect(runner.correct_all_variables[:corrected]).to eq(1)
      expect(runner.correct_variable(variable_id: id)).to include(current_value: 0.92, correction_rate: 0.04)
    end
    expect(runner.correct_variable(variable_id: id)).to include(current_value: 0.72, correction_rate: 0.2)
    expect(runner.correct_variable(variable_id: paused)).to include(current_value: 1.0, correction_count: 0)
  end

  it 'uses the configured balance and deviation thresholds in both variable and aggregate reports' do
    id = runner.create_cognitive_variable(name: 'a', setpoint: 0.5, tolerance: 0.1, initial_value: 0.8)[:id]
    expect(runner.homeostasis_report[:overall_balance_label]).to eq(:normal)
    variables = { min_balance_span: 0.25, balance_tolerance_multiplier: 6.0,
                  balance_thresholds: { stable: 0.5 }, deviation_thresholds: { major: 0.3 } }
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: variables } } }) do
      var = runner.perturb_variable(variable_id: id, amount: 0)
      expect(var).to include(balance_score: 0.5, balance_label: :stable, deviation_label: :major)
      expect(runner.homeostasis_report).to include(overall_balance: 0.5, overall_balance_label: :stable)
    end
    expect(runner.perturb_variable(variable_id: id, amount: 0)).to include(balance_label: :normal, deviation_label: :moderate)
  end

  it 'honors configured report lengths and explicit limits, including zero' do
    4.times { |index| runner.create_cognitive_variable(name: index.to_s) }
    variables = { report_limit: 2, summary_limit: 0 }
    Legion::Settings.with_overlay(extensions: { agentic: { homeostasis: { variables: variables } } }) do
      expect(runner.most_deviated_report[:variables].size).to eq(2)
      expect(runner.most_deviated_report(limit: 1)[:variables].size).to eq(1)
      expect(runner.homeostasis_report[:most_deviated]).to be_empty
    end
    expect(runner.homeostasis_report[:most_deviated].size).to eq(3)
  end

  describe '#perturb_variable' do
    it 'perturbs a known variable' do
      created = runner.create_cognitive_variable(name: 'x')
      result = runner.perturb_variable(variable_id: created[:id], amount: 0.2)
      expect(result[:success]).to be true
      expect(result[:current_value]).to be_within(0.01).of(0.7)
    end

    it 'returns error for unknown variable' do
      result = runner.perturb_variable(variable_id: 'bad', amount: 0.1)
      expect(result[:success]).to be false
    end
  end

  describe '#correct_variable' do
    it 'corrects a deviated variable' do
      created = runner.create_cognitive_variable(name: 'x')
      runner.perturb_variable(variable_id: created[:id], amount: 0.3)
      result = runner.correct_variable(variable_id: created[:id])
      expect(result[:success]).to be true
      expect(result[:current_value]).to be < 0.8
    end
  end

  describe '#correct_all_variables' do
    it 'returns corrected count' do
      result = runner.correct_all_variables
      expect(result[:success]).to be true
      expect(result[:corrected]).to eq(0)
    end
  end

  describe '#homeostasis_report' do
    it 'returns comprehensive report' do
      runner.create_cognitive_variable(name: 'a')
      result = runner.homeostasis_report
      expect(result[:success]).to be(true)
      expect(result).to include(:total_variables, :overall_balance, :stress_index)
    end
  end

  describe '#update_cognitive_homeostasis' do
    it 'returns corrected and stats' do
      result = runner.update_cognitive_homeostasis
      expect(result[:success]).to be true
      expect(result).to include(:corrected, :stats)
    end
  end

  describe '#cognitive_homeostasis_stats' do
    it 'returns engine stats' do
      result = runner.cognitive_homeostasis_stats
      expect(result[:success]).to be(true)
      expect(result).to include(:total_variables, :overall_balance)
    end
  end
end
