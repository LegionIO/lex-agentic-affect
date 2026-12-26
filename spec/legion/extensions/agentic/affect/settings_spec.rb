# frozen_string_literal: true

require 'open3'
require 'rbconfig'

RSpec.describe Legion::Extensions::Agentic::Affect do
  it 'registers the gem defaults once even when Self loads initiative scoring before discovery' do
    output, status = Open3.capture2e({ 'LEGION_DNS_BOOTSTRAP' => 'false' }, RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
      require 'legion/settings'
      require 'tempfile'

      Tempfile.create(['affect', '.json']) do |file|
        profile = { initiative_drive: { max_clarification_bonus: 0 }, reappraisal: { llm_enabled: false },
                    emotion: { gut: { confidence_threshold: 0.9 } }, resonance: { vigilance: 0, learning_rate: 0, max_categories: 1 } }
        File.write(file.path, Legion::JSON.dump({ extensions: { agentic: { affect: profile } } }))
        Legion::Settings.load(config_file: file.path)
        Legion::Settings.get.load_module_settings(extensions: { agentic: { sibling: { active: true } } })
        require 'legion/extensions/agentic/affect/helpers/initiative_drive'

        drive = Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive
        abort 'ignored zero' unless drive.call(reports: [], uncertainty: 1.0, inferred: true)[:clarification_bonus].zero?
        require 'legion/extensions/agentic/affect'
        affect = Legion::Extensions::Agentic::Affect
        abort 'ignored false or lost token budget' unless affect.settings[:reappraisal] == affect.default_settings[:reappraisal].merge(llm_enabled: false)
        engine = Legion::Extensions::Agentic::Affect::Resonance::Helpers::ResonanceEngine.new
        engine.present_input(input: [1, 0])
        abort 'ignored zero vigilance' unless engine.present_input(input: [0, 1])[:outcome] == :resonance
        abort 'ignored zero learning rate' unless engine.resonance_report[:categories].first[:prototype] == [1.0, 0.0]
        abort 'missing client' unless Legion::Extensions::Agentic::Affect::Motivation::Client.new.signal_drive(drive: :novelty, signal: 0.8)[:success]
        client = Legion::Extensions::Agentic::Affect::Emotion::Client.new
        valences = [client.evaluate_partner_absence[:valence]]
        evidence = %w[first second].map { |id| { event_id: id, direction: :support } }
        abort 'ignored confidence threshold' unless client.gut_instinct(valences: valences, memory_signals: evidence)[:reliable] == false

        updated = { initiative_drive: { max_clarification_bonus: 0.01 }, reappraisal: { max_tokens: 80 } }
        File.write(file.path, Legion::JSON.dump({ extensions: { agentic: { affect: updated } } }))
        Legion::Settings.reload!
        abort 'lost sibling' unless Legion::Settings[:extensions][:agentic][:sibling][:active]
        abort 'stale settings' unless affect.settings[:reappraisal] == affect.default_settings[:reappraisal].merge(max_tokens: 80)
        abort 'stale vigilance' unless engine.present_input(input: [0, 1])[:created]
        abort 'stale capacity' unless engine.category_count == 2
        abort 'stale bonus' unless drive.call(reports: [], uncertainty: 1.0, inferred: true)[:clarification_bonus] == 0.01
        abort 'missing defaults' unless client.gut_instinct(valences: valences, memory_signals: evidence)[:reliable]
      end
    RUBY
    expect(status).to be_success, output
  end

  it 'uses only the Affect scope on a foreign runner host without rebuilding defaults' do
    host = Object.new
    host.extend(Legion::Extensions::Agentic::Affect::Emotion::Runners::Valence)
    host.extend(Legion::Extensions::Agentic::Affect::Emotion::Runners::Gut)
    expect(described_class).not_to receive(:default_settings)
    # The logger can consult the host's own settings, but scoring belongs to Affect.
    allow(host).to receive(:segments).and_return(%i[agentic sibling])
    config = { emotion: { valence: { source_urgency: { partner_absence: 0.85 } }, gut: { confidence_threshold: 0.9 } } }
    Legion::Settings.with_overlay(extensions: { agentic: { affect: config, sibling: { emotion: false } } }) do
      expect(host.settings[:emotion]).to be(false)
      valence = host.evaluate_partner_absence[:valence]
      expect(valence[:urgency]).to eq(0.85)
      support = %w[first second].map { |id| { event_id: id, direction: :support } }
      expect(host.gut_instinct(valences: [valence], memory_signals: support)[:reliable]).to be(false)
      expect(Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive.call(reports: [], uncertainty: 1.0, inferred: true)[:reports]).to eq(0)
      expect(Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::LlmEnhancer.available?).to be(false)
    end
  end

  it 'keeps simultaneous initiative overlays independent of each other and global defaults' do
    drive = Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive
    ready = Queue.new
    start = Queue.new
    workers = [0, 0.03].map do |cap|
      Thread.new do
        Legion::Settings.with_overlay(extensions: { agentic: { affect: { initiative_drive: { max_clarification_bonus: cap } } } }) do
          ready << true
          start.pop
          drive.call(reports: [], uncertainty: 1.0, inferred: true)[:clarification_bonus]
        end
      end
    end
    workers.size.times { ready.pop }
    workers.size.times { start << true }
    expect(workers.map(&:value)).to eq([0.0, 0.03])
    expect(drive.call(reports: [], uncertainty: 1.0, inferred: true)[:clarification_bonus]).to eq(0.05)
  end

  it 'loads the reappraisal runner and resonance engine directly outside the host' do
    output, status = Open3.capture2e({ 'LEGION_DNS_BOOTSTRAP' => 'false' }, RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
      require 'legion/extensions/agentic/affect/resonance/helpers/resonance_engine'
      engine = Legion::Extensions::Agentic::Affect::Resonance::Helpers::ResonanceEngine.new
      abort unless engine.present_input(input: [0.5])[:created]
      require 'legion/extensions/agentic/affect/reappraisal/runners/cognitive_reappraisal'
      runner = Object.new.extend(Legion::Extensions::Agentic::Affect::Reappraisal::Runners::CognitiveReappraisal)
      event = runner.register_event(content: 'failed check', appraisal: 'blocked', valence: -0.6, intensity: 0.4)
      abort unless runner.auto_reappraise_event(event_id: event[:event_id])[:success]
    RUBY
    expect(status).to be_success, output
  end
end
