# frozen_string_literal: true

require 'legion/extensions/agentic/affect/helpers/initiative_drive'
require 'legion/extensions/agentic/affect/reappraisal/helpers/llm_enhancer'

RSpec.describe Legion::Extensions::Agentic::Affect do
  let(:events) { [] }

  def record(receiver)
    logger = receiver.log
    %i[debug info warn].each do |level|
      allow(logger).to receive(level) do |*args, &message|
        expect(args).to be_empty
        events << [level, message.call]
      end
    end
  end

  it 'explains scoped valence and the independent evidence behind a signal' do
    client = described_class::Emotion::Client.new
    record(client)
    value = client.evaluate_valence(signal: {}, domain: 'hidden_domain', domain_count: 3)
    support = { event_id: 'hidden_event', direction: :support }
    contrary = { event_id: 'hidden_counterexample', direction: :contradict }
    gut = client.gut_instinct(valences: [value[:valence]], memory_signals: [support, support, contrary])
    expect(gut).to include(reliable: false, basis: :insufficient_data)
    expect(events.first).to match([:debug, a_string_including('action=evaluate_valence scoped=true', 'familiarity=')])
    expect(events.last).to match([:debug, a_string_including('support=1 contradictions=1', 'reliable=false')])
    expect(events.to_s).not_to include('hidden_')
  end

  it 'reports only accepted initiative evidence' do
    drive = described_class::Helpers::InitiativeDrive
    record(drive)
    report = { source: 'human', kind: 'benefit', success: false, id: 'b' * 64 }
    records = [report, report, report.merge(generated: true, id: 'a' * 64)]
    result = drive.call(reports: records, uncertainty: 0.0, inferred: false)
    expect(result).to include(reports: 1, reason: :negative_surprise)
    expect(events.last).to match([:debug, a_string_including('action=initiative_drive reports=1', 'reason=negative_surprise')])
    expect(events.to_s).not_to match(/[ab]{64}/)
  end

  it 'distinguishes skipped measurement from active recovery' do
    client = described_class::Fatigue::Client.new
    record(client)
    expect(client.update_fatigue(tick_results: { success: false })[:status]).to eq(:skipped)
    expect(client.update_fatigue(tick_results: { mode: :resting })[:status]).to eq(:completed)
    expect(events.map(&:last)).to match([a_string_including('reason=no_usable_measurement'), a_string_including('resting=true')])
  end

  it 'warns on an invalid reappraisal result and leaves the optional fallback unchanged' do
    enhancer = described_class::Reappraisal::Helpers::LlmEnhancer
    record(enhancer)
    allow(enhancer).to receive(:inference_available?).and_return(true)
    allow(enhancer).to receive(:request).and_return(valid: true, data: { new_appraisal: 'hidden_answer', extra: true })
    value = enhancer.generate_reappraisal(event_content: 'hidden_input', initial_appraisal: 'hidden_state',
                                          strategy: :distancing, valence: -0.5, intensity: 0.3)
    expect(value).to be_nil
    expect(events.last).to match([:warn, a_string_including('reason=invalid_response')])
    expect(events.to_s).not_to include('hidden_')
  end

  it 'emits no activity from fresh, idle timer targets' do
    {
      described_class::Emotion::Client.new       => :decay_momentum,
      described_class::Empathy::Client.new       => :decay_models,
      described_class::Fatigue::Client.new       => :update_fatigue,
      described_class::Flow::Client.new          => :update_flow,
      described_class::Interoception::Client.new => :update_interoception,
      described_class::Mood::Client.new          => :update_mood,
      described_class::Reappraisal::Client.new   => :regulate_pending_events,
      described_class::Regulation::Client.new    => :update_emotional_regulation,
      described_class::Resilience::Client.new    => :update_resilience,
      described_class::SomaticMarker::Client.new => :update_somatic_markers
    }.each do |client, function|
      record(client)
      client.public_send(function)
    end
    expect(events).to be_empty
  end
end
