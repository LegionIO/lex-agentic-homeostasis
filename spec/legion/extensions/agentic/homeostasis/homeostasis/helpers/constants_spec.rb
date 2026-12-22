# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants do
  it 'keeps the fixed balance and deviation vocabularies in descending order' do
    balance = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::BALANCE_LABELS
    deviation = Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::DEVIATION_LABELS
    expect(balance).to be_frozen
    expect(balance).to eq(%i[optimal stable normal strained critical])
    expect(deviation).to be_frozen
    expect(deviation).to eq(%i[extreme major moderate minor negligible])
  end

  it 'defines VARIABLE_CATEGORIES as a frozen array' do
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::VARIABLE_CATEGORIES).to be_frozen
    expect(Legion::Extensions::Agentic::Homeostasis::Homeostasis::Helpers::Constants::VARIABLE_CATEGORIES).to include(:arousal, :attention, :cognitive_load)
  end
end
