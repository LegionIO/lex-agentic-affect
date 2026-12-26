# frozen_string_literal: true

require 'legion/extensions/agentic/affect/reappraisal/helpers/llm_enhancer'

RSpec.describe Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::LlmEnhancer do
  subject(:enhancer) { described_class }

  let(:event) do
    { event_content: 'production outage', initial_appraisal: 'catastrophic failure',
      strategy: :benefit_finding, valence: -0.7, intensity: 0.5 }
  end

  it 'supports a standalone installation without the optional plugin' do
    hide_const('Legion::LLM')
    expect(enhancer.log).not_to receive(:unknown)
    expect(enhancer.available?).to be(false)
    expect(enhancer.generate_reappraisal(**event)).to be_nil
  end

  context 'with the optional LLM helper loaded after Affect' do
    let(:client) { double('structured output') }
    let(:answer) { { valid: true, data: { new_appraisal: '  The incident exposed a missing recovery step.  ' } } }

    before do
      stub_const('Legion::LLM', Module.new)
      stub_const('Legion::LLM::LLMError', Class.new(StandardError))
      stub_const('Legion::LLM::Errors', Module.new)
      %w[InvalidRequest InvalidRoutingContext CapabilityUnsupported].each do |type|
        stub_const("Legion::LLM::Errors::#{type}", Class.new(Legion::LLM::LLMError))
      end

      # Mirror the host helper's public keyword contract without a host dependency.
      endpoint = client
      helper = Module.new do
        define_method(:llm_structured) do |messages:, schema:, **opts|
          endpoint.structured(messages: messages, schema: schema, **opts)
        end
      end
      stub_const('Legion::LLM::Helper', helper)
      allow(Legion::LLM).to receive(:started?).and_return(true)
      allow(Legion::LLM).to receive(:settings).and_return({ enabled: true })
      allow(client).to receive(:structured).and_return(answer)
    end

    it 'sends one governed service request without recursive advisory, debate or a tool selection' do
      versioned_client = "lex-agentic-affect/#{Legion::Extensions::Agentic::Affect::VERSION}"
      expect(client).to receive(:structured).once do |messages:, system:, schema:, caller:, **options|
        expect(messages.size).to eq(1)
        expect(messages.first[:role]).to eq(:user)
        expect(Legion::JSON.load(messages.first[:content])).to eq(event.merge(strategy: 'benefit_finding'))
        expect(system).to eq(described_class::SYSTEM_PROMPT)
        expect(system).not_to include(event[:event_content])
        expect(schema).to eq(type: 'object', properties: { new_appraisal: { type: 'string' } },
                             required: ['new_appraisal'], additionalProperties: false)
        expect(caller).to eq(
          extension: 'lex-agentic-affect', mode: :reappraisal, operation: :generate_reappraisal,
          class: enhancer.name, client: versioned_client, user_agent: versioned_client,
          requested_by: { identity: 'gaia:mind', type: :service, credential: :internal }
        )
        expect(options).to eq(tools: [], tool_choice: { mode: :none }, debate: false, max_tokens: 256)
        answer
      end
      expect(enhancer.available?).to be(true)
      result = enhancer.generate_reappraisal(**event, caller: { requested_by: { type: :human } }, debate: true)
      expect(result).to eq(new_appraisal: 'The incident exposed a missing recovery step.')
    end

    it 'marks the actual structured call once with the serialized byte sizes and no appraisal text' do
      input = event.merge(event_content: '復旧の確認')
      content = Legion::JSON.dump(input)
      expect(content.bytesize).to be > content.length
      system_bytes = Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::LlmEnhancer::SYSTEM_PROMPT.bytesize
      marker = 'action=gaia_llm_call source=lex-agentic-affect operation=generate_reappraisal api=structured ' \
               "input_bytes=#{content.bytesize} system_bytes=#{system_bytes} max_tokens=80"
      expect(enhancer.log).to receive(:unknown).with(marker).once.ordered
      expect(client).to receive(:structured).once.ordered do |messages:, **|
        expect(messages).to eq([{ role: :user, content: content }])
        answer
      end
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { reappraisal: { max_tokens: 80 } } } }) do
        expect(enhancer.generate_reappraisal(**input)).to include(:new_appraisal)
      end
    end

    it 'does not mark a request that cannot be serialized' do
      expect(enhancer.log).not_to receive(:unknown)
      expect(client).not_to receive(:structured)
      error = ArgumentError.new('invalid event')
      allow(enhancer).to receive(:json_dump).and_raise(error)
      expect { enhancer.generate_reappraisal(**event) }.to raise_error(error)
    end

    it 'uses the extension token budget without mutating operator settings' do
      config = { reappraisal: { max_tokens: 80 }.freeze }.freeze
      expect(client).to receive(:structured).with(hash_including(max_tokens: 80)).and_return(answer)
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        enhancer.generate_reappraisal(**event)
      end
    end

    it 'stays local if the plugin is stopped or either layer is disabled' do
      expect(enhancer.log).not_to receive(:unknown)
      expect(client).not_to receive(:structured)
      allow(Legion::LLM).to receive(:started?).and_return(false)
      expect(enhancer.generate_reappraisal(**event)).to be_nil
      allow(Legion::LLM).to receive(:started?).and_return(true)
      allow(Legion::LLM).to receive(:settings).and_return({ enabled: false })
      expect(enhancer.generate_reappraisal(**event)).to be_nil
      allow(Legion::LLM).to receive(:settings).and_return({ enabled: true })
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { reappraisal: { llm_enabled: false } } } }) do
        expect(enhancer.available?(options: { llm_enabled: true })).to be(false)
        expect(enhancer.generate_reappraisal(**event)).to be_nil
      end
      expect(enhancer.available?).to be(true)
    end

    it 'rejects malformed configuration before dispatch' do
      expect(enhancer.log).not_to receive(:unknown)
      expect(client).not_to receive(:structured)
      [{ llm_enabled: 'true' }, { max_tokens: 0 }, { max_tokens: 1.5 }].each do |options|
        Legion::Settings.with_overlay(extensions: { agentic: { affect: { reappraisal: options } } }) do
          expect { enhancer.generate_reappraisal(**event) }.to raise_error(ArgumentError, /reappraisal/)
        end
      end
    end

    it 'reports a settings read failure once on direct availability checks' do
      error = IOError.new('configuration read failed')
      expect(Legion::Extensions::Agentic::Affect).to receive(:settings).once.and_raise(error)
      expect(enhancer).to receive(:handle_exception).once.with(equal(error), level: :warn, operation: 'affect.reappraisal.settings').and_call_original
      expect(client).not_to receive(:structured)
      expect(enhancer.available?).to be(false)
    end

    it 'stays local on a settings timeout and retries the settings read on the next event' do
      error = Timeout::Error.new('configuration timed out')
      expect(Legion::Extensions::Agentic::Affect).to receive(:settings).once.ordered.and_raise(error)
      expect(Legion::Extensions::Agentic::Affect).to receive(:settings).once.ordered.and_call_original
      expect(enhancer).to receive(:handle_exception).once.with(equal(error), level: :warn, operation: 'affect.reappraisal.settings').and_call_original
      expect(client).to receive(:structured).once.and_return(answer)
      expect(enhancer.generate_reappraisal(**event)).to be_nil
      expect(enhancer.generate_reappraisal(**event)).to eq(new_appraisal: 'The incident exposed a missing recovery step.')
    end

    it 'preserves manual and mechanical appraisals without dispatch if the model setting is unavailable' do
      error = Errno::EACCES.new('test configuration')
      options = Legion::Extensions::Agentic::Affect.settings[:reappraisal]
      allow(options).to receive(:[]).and_call_original
      expect(options).to receive(:[]).with(:llm_enabled).twice.and_raise(error)
      expect(enhancer).to receive(:handle_exception).twice.with(equal(error), level: :warn, operation: 'affect.reappraisal.settings').and_call_original
      expect(client).not_to receive(:structured)
      engine = Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::ReappraisalEngine.new
      runner = Legion::Extensions::Agentic::Affect::Reappraisal::Client.new(engine: engine)
      input = { content: event[:event_content], valence: event[:valence], intensity: event[:intensity], appraisal: event[:initial_appraisal] }
      manual = runner.register_event(**input)[:event_id]
      automatic = runner.register_event(**input)[:event_id]
      runner.reappraise_event(event_id: manual, strategy: event[:strategy], new_appraisal: 'manual recovery')
      runner.auto_reappraise_event(event_id: automatic)
      expect(engine.events[manual].appraisal).to eq('manual recovery')
      expect(engine.events[automatic].appraisal).to eq(engine.class.mechanical_appraisal(:reinterpretation, event[:valence]))
    end

    it 'surfaces broken settings and programming errors without logging them as temporary failures' do
      expect(enhancer).not_to receive(:handle_exception)
      expect(client).not_to receive(:structured)
      [false, { reappraisal: nil }, { reappraisal: { llm_enabled: 'false' } }].each do |config|
        Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
          expect { enhancer.available? }.to raise_error(ArgumentError)
          expect { enhancer.generate_reappraisal(**event) }.to raise_error(ArgumentError)
        end
      end
      error = NoMethodError.new('bad settings accessor')
      allow(Legion::Extensions::Agentic::Affect).to receive(:settings).and_raise(error)
      expect { enhancer.available? }.to raise_error(error)
      expect { enhancer.generate_reappraisal(**event) }.to raise_error(error)
    end

    it 'reports the original readiness exception once and keeps the mechanical fallback' do
      error = IOError.new('status unavailable')
      allow(Legion::LLM).to receive(:started?).and_raise(error)
      expect(enhancer).to receive(:handle_exception).once.with(equal(error), level: :warn, operation: 'affect.reappraisal.available').and_call_original
      expect(client).not_to receive(:structured)
      expect(enhancer.generate_reappraisal(**event)).to be_nil
    end

    it 'reports original provider errors and timeouts without retrying via another API' do
      expect(enhancer.log).to receive(:unknown).with(a_string_including('action=gaia_llm_call')).twice
      [Legion::LLM::LLMError.new('no eligible lane'), Timeout::Error.new('timed out')].each do |error|
        expect(client).to receive(:structured).once.and_raise(error)
        expect(enhancer).to receive(:handle_exception).once.with(equal(error), level: :warn, operation: 'affect.reappraisal.generate').and_call_original
        expect(enhancer.generate_reappraisal(**event)).to be_nil
      end
    end

    it 'keeps a supplied appraisal after a provider failure' do
      error = Legion::LLM::LLMError.new('provider offline')
      allow(client).to receive(:structured).and_raise(error)
      expect(enhancer).to receive(:handle_exception).once.with(equal(error), level: :warn, operation: 'affect.reappraisal.generate').and_call_original
      engine = Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::ReappraisalEngine.new
      runner = Legion::Extensions::Agentic::Affect::Reappraisal::Client.new(engine: engine)
      registered = runner.register_event(content: event[:event_content], valence: event[:valence],
                                         intensity: event[:intensity], appraisal: event[:initial_appraisal])
      result = runner.reappraise_event(event_id: registered[:event_id], strategy: event[:strategy], new_appraisal: 'manual recovery')
      expect(result[:success]).to be(true)
      expect(engine.events[registered[:event_id]].appraisal).to eq('manual recovery')
    end

    it 'propagates programming and invalid-request errors' do
      [ArgumentError, NoMethodError, Legion::LLM::Errors::InvalidRequest, Legion::LLM::Errors::InvalidRoutingContext,
       Legion::LLM::Errors::CapabilityUnsupported].each do |type|
        allow(client).to receive(:structured).and_raise(type)
        expect { enhancer.generate_reappraisal(**event) }.to raise_error(type)
      end
    end

    it 'rejects missing, invalid, malformed, blank and unexpected fields' do
      [nil, 'text', { valid: false, data: { new_appraisal: 'untrusted' } }, { valid: true, data: nil },
       { valid: true, data: { new_appraisal: '  ' } }, { valid: true, data: { new_appraisal: 1 } },
       { valid: true, data: { new_appraisal: 'ok', unexpected: true } }].each do |output|
        allow(client).to receive(:structured).and_return(output)
        expect(enhancer.generate_reappraisal(**event)).to be_nil
      end
    end

    Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants::STRATEGIES.each do |strategy|
      it "forwards the #{strategy} strategy" do
        expect(client).to receive(:structured) do |messages:, **|
          expect(Legion::JSON.load(messages.first[:content])[:strategy]).to eq(strategy.to_s)
          answer
        end
        expect(enhancer.generate_reappraisal(**event, strategy: strategy)).to include(:new_appraisal)
      end
    end
  end
end
