# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants do
  it 'keeps the tie order of the seven regulated subsystems' do
    names = %i[
      emotional_arousal curiosity_intensity cognitive_load memory_health
      prediction_accuracy trust_stability attention_breadth
    ]
    expect(Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SUBSYSTEM_NAMES).to eq(names)
  end

  it 'defines the three signal types' do
    expect(Legion::Extensions::Agentic::Homeostasis::Core::Helpers::Constants::SIGNAL_TYPES).to contain_exactly(:dampen, :amplify, :hold)
  end
end
