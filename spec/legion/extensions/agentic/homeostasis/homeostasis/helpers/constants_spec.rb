# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants do
  it 'defines MAX_VARIABLES' do
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::MAX_VARIABLES).to eq(100)
  end

  it 'provides variable defaults at the extension root' do
    expect(Legion::Extensions::Agentic::Homeostasis.default_settings[:variables]).to eq(
      setpoint: 0.5, tolerance: 0.15, correction_rate: 0.08, drift_rate: 0.02
    )
  end

  it 'defines BALANCE_LABELS as a frozen hash' do
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::BALANCE_LABELS).to be_frozen
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::BALANCE_LABELS.size).to eq(5)
  end

  it 'defines DEVIATION_LABELS as a frozen hash' do
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::DEVIATION_LABELS).to be_frozen
  end

  it 'defines VARIABLE_CATEGORIES as a frozen array' do
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::VARIABLE_CATEGORIES).to be_frozen
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::VARIABLE_CATEGORIES).to include(:arousal, :attention, :cognitive_load)
  end
end
