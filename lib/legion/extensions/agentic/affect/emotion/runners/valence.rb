# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/emotion/helpers/valence'
require 'legion/extensions/agentic/affect/emotion/helpers/baseline'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Emotion
          module Runners
            module Valence
              include Legion::Logging::Helper

              # Standalone runner hosts do not load the optional LegionIO host.
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def evaluate_valence(signal:, source_type: :ambient, deadline: nil, domain: nil, domain_count: nil, **)
                score_valence(signal: signal, source_type: source_type, deadline: deadline, domain: domain, domain_count: domain_count,
                              affect: Legion::Extensions::Agentic::Affect.settings)
              end

              def score_valence(signal:, source_type:, affect:, deadline: nil, domain: nil, domain_count: nil, **)
                raise ArgumentError, 'agentic.affect.emotion must be a hash' unless affect.is_a?(Hash) && affect[:emotion].is_a?(Hash)

                scoring = affect[:emotion][:valence]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.valence!(values: scoring)
                adaptation = affect[:emotion][:baseline]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.baseline!(values: adaptation)
                # A caller supplying history owns its scope. Do not read or
                # advance a shared receiver's baseline or domain counters.
                scoped = !domain_count.nil?
                baseline = if scoped
                             Legion::Extensions::Agentic::Affect::Helpers::Validation.nonnegative_integer!(value: domain_count, path: 'domain_count')
                             Legion::Extensions::Agentic::Affect::Emotion::Helpers::Baseline.new(adaptation: adaptation)
                           else
                             @emotion_baseline ||= Legion::Extensions::Agentic::Affect::Emotion::Helpers::Baseline.new(adaptation: adaptation)
                           end
                inputs = scoring[:signal_defaults]
                # Absent and false hints use the configured default. An explicit numeric zero is evidence.
                inputs = inputs.to_h { |field, default| [field, signal[field] || default] } if signal.is_a?(Hash)

                urgency_raw = compute_urgency(hint: inputs[:urgency_hint], source_type: source_type, deadline: deadline, scoring: scoring)
                importance_raw = compute_importance(inputs: inputs, weights: scoring[:importance_weights])
                novelty_raw = inputs[:novelty_score]
                familiarity = compute_familiarity(domain: domain, domain_count: domain_count, saturation: scoring[:familiarity_saturation])

                valence = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(
                  urgency:     baseline.normalize(urgency_raw, :urgency, minimum_stddev: adaptation[:minimum_stddev]),
                  importance:  baseline.normalize(importance_raw, :importance, minimum_stddev: adaptation[:minimum_stddev]),
                  novelty:     baseline.normalize(novelty_raw, :novelty, minimum_stddev: adaptation[:minimum_stddev]),
                  familiarity: familiarity
                )

                unless scoped
                  raw = { urgency: urgency_raw, importance: importance_raw, novelty: novelty_raw, familiarity: familiarity }
                  raw.each { |dim, value| baseline.update(dim, value, alpha: adaptation[:alpha]) }
                  record_domain_signal(domain: domain)
                end

                magnitude = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.magnitude(valence)
                dominant = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.dominant_dimension(valence)

                log.debug do
                  "action=evaluate_valence scoped=#{scoped} magnitude=#{magnitude.round(3)} dominant=#{dominant} " \
                    "urgency=#{valence[:urgency].round(3)} importance=#{valence[:importance].round(3)} " \
                    "novelty=#{valence[:novelty].round(3)} familiarity=#{valence[:familiarity].round(3)}"
                end
                {
                  valence:            valence,
                  magnitude:          magnitude,
                  dominant_dimension: dominant,
                  arousal:            Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.compute_arousal([valence])
                }
              end

              private :score_valence

              def aggregate_valences(valences:, **)
                aggregated = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.aggregate(valences)
                arousal = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.compute_arousal(valences)
                dominant = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.dominant_dimension(aggregated)

                log.debug { "action=aggregate_valences count=#{valences.size} arousal=#{arousal.round(3)} dominant=#{dominant}" } if valences.any?
                {
                  aggregate: aggregated,
                  arousal:   arousal,
                  dominant:  dominant,
                  count:     valences.size
                }
              end

              def modulate_attention(base_salience:, valence:, **)
                modulated = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.modulate_salience(base_salience, valence)
                boost = modulated - base_salience
                log.debug do
                  "action=modulate_attention base=#{base_salience.round(3)} " \
                    "modulated=#{modulated.round(3)} boost=#{boost.round(3)}"
                end
                { original: base_salience, modulated: modulated, boost: boost }
              end

              def compute_arousal(valences:, **)
                arousal = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.compute_arousal(valences)
                log.debug { "action=compute_arousal count=#{valences.size} arousal=#{arousal.round(3)}" } if valences.any?
                { arousal: arousal }
              end

              def evaluate_partner_absence(consecutive_misses: 1, **)
                affect = Legion::Extensions::Agentic::Affect.settings
                raise ArgumentError, 'agentic.affect.emotion must be a hash' unless affect.is_a?(Hash) && affect[:emotion].is_a?(Hash)

                scoring = affect[:emotion][:valence]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.valence!(values: scoring)
                absence = affect[:emotion][:partner_absence]
                importance = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.absence_importance(consecutive_misses, absence: absence)

                valence = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(
                  urgency:     scoring[:source_urgency][:partner_absence],
                  importance:  importance,
                  novelty:     absence[:novelty],
                  familiarity: absence[:familiarity]
                )

                magnitude = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.magnitude(valence)
                dominant = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.dominant_dimension(valence)

                log.debug do
                  "action=evaluate_partner_absence misses=#{consecutive_misses} importance=#{importance.round(3)} " \
                    "magnitude=#{magnitude.round(3)}"
                end
                { valence: valence, magnitude: magnitude, dominant_dimension: dominant,
                  event: :partner_absence, consecutive_misses: consecutive_misses }
              end

              def raise_urgency_for_knowledge_vulnerability(domains_at_risk:, severity: :warning, urgency_boost: nil, **)
                affect = Legion::Extensions::Agentic::Affect.settings
                alert = affect[:emotion][:knowledge_vulnerability]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.knowledge_vulnerability!(values: alert)
                urgency_boost = alert[:urgency_boost] if urgency_boost.nil?
                boost = severity.to_sym == :critical ? [urgency_boost * alert[:critical_multiplier], 1.0].min : urgency_boost.to_f
                signal = { urgency_hint: boost, domain_weight: alert[:domain_weight], impact_scope: alert[:impact_scope],
                           outcome_severity: boost, novelty_score: alert[:novelty_score] }
                result = score_valence(signal: signal, source_type: :mesh_priority, affect: affect)

                log.info do
                  "action=raise_urgency_for_knowledge_vulnerability domains=#{Array(domains_at_risk).size} " \
                    "boost=#{boost.round(3)} urgency=#{result[:valence][:urgency].round(3)}"
                end
                result.merge(event: :knowledge_vulnerability, domains_at_risk: Array(domains_at_risk), urgency_boost: boost)
              end

              private

              def domain_counts
                @domain_counts ||= Hash.new(0)
              end

              def record_domain_signal(domain:, **)
                return unless domain

                domain_counts[domain] += 1
              end

              def compute_urgency(hint:, source_type:, deadline:, scoring:, **)
                deadline_urgency = 0.0
                if deadline
                  remaining = [(deadline - Time.now.utc).to_f, 0.0].max
                  deadline_urgency = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(
                    1.0 - (remaining / scoring[:deadline_window_seconds])
                  )
                end

                # Only the caller's source type selects a score. Signal fields cannot supply a source or weights.
                source = scoring[:source_urgency].fetch(source_type) { scoring[:unknown_source_urgency] }
                weights = scoring[:urgency_weights]
                (deadline_urgency * weights[:deadline]) + (source * weights[:source]) + (hint * weights[:hint])
              end

              def compute_importance(inputs:, weights:, **)
                (inputs[:domain_weight] * weights[:domain]) + (inputs[:impact_scope] * weights[:impact]) +
                  ((1.0 - inputs[:reversibility]) * weights[:irreversibility]) + (inputs[:outcome_severity] * weights[:severity])
              end

              def compute_familiarity(domain:, domain_count:, saturation:, **)
                signal_count = if !domain || domain.to_s.strip.empty?
                                 0
                               elsif domain_count.nil?
                                 domain_counts.fetch(domain, 0)
                               else
                                 domain_count
                               end
                Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(signal_count.fdiv(saturation))
              end
            end
          end
        end
      end
    end
  end
end
