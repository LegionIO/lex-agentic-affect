# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Resonance
          module Runners
            module CognitiveResonance
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def present_input(input:, engine: nil, **)
                resonance_engine = engine || default_engine
                if input.nil? || input.empty?
                  log.debug { 'action=present_input status=skipped reason=empty_input' }
                  return { success: false, error: :empty_input }
                end

                result = resonance_engine.present_input(input: input)
                log.debug { "action=present_input outcome=#{result[:outcome]} quality=#{result[:quality].round(3)}" }
                { success: true }.merge(result)
              end

              def classify(input:, engine: nil, **)
                resonance_engine = engine || default_engine
                if input.nil? || input.empty?
                  log.debug { 'action=classify status=skipped reason=empty_input' }
                  return { success: false, error: :empty_input }
                end

                normalized = input.map { |v| v.to_f.clamp(0.0, 1.0) }
                match = resonance_engine.best_match(normalized)

                if match
                  quality_label = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.match_label(match[:quality])
                  log.debug { "action=classify quality=#{match[:quality].round(3)} label=#{quality_label}" }
                  {
                    success:     true,
                    found:       true,
                    category_id: match[:id],
                    quality:     match[:quality],
                    label:       quality_label
                  }
                else
                  log.debug { 'action=classify status=skipped reason=no_categories' }
                  { success: true, found: false, category_id: nil, quality: 0.0, label: :none }
                end
              end

              def adjust_vigilance(amount:, engine: nil, **)
                resonance_engine = engine || default_engine
                clamped_amount   = amount.to_f.clamp(-1.0, 1.0)
                new_vigilance    = resonance_engine.adjust_vigilance(amount: clamped_amount)
                vigilance_label  = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.vigilance_label(new_vigilance)

                log.debug { "action=adjust_vigilance vigilance=#{new_vigilance.round(3)} label=#{vigilance_label}" }
                {
                  success:         true,
                  vigilance:       new_vigilance,
                  vigilance_label: vigilance_label,
                  adjustment:      clamped_amount
                }
              end

              def resonance_report(engine: nil, **)
                resonance_engine = engine || default_engine
                report = resonance_engine.resonance_report
                log.debug do
                  "action=resonance_report categories=#{report[:category_count]} " \
                    "vigilance=#{report[:vigilance].round(3)}"
                end
                { success: true }.merge(report)
              end

              def category_count(engine: nil, **)
                resonance_engine = engine || default_engine
                count = resonance_engine.category_count
                log.debug { "action=category_count count=#{count}" }
                { success: true, count: count }
              end

              def reset_engine(**)
                @default_engine = nil
                log.info { 'action=reset_engine status=reset' }
                { success: true, reset: true }
              end

              private

              def default_engine
                @default_engine ||= Legion::Extensions::Agentic::Affect::Resonance::Helpers::ResonanceEngine.new
              end
            end
          end
        end
      end
    end
  end
end
