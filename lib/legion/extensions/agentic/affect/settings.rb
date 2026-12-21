# frozen_string_literal: true

require 'legion/settings'
require 'legion/settings/helper'
require 'legion/extensions/agentic/affect/reward/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        # Resolve the gem scope even when a nested runner is mixed into a GAIA host.
        extend Legion::Settings::Helper

        MAX_CLARIFICATION_BONUS = 0.05

        def self.default_settings(**)
          {
            emotion:          {
              valence: {
                deadline_window_seconds: 86_400,
                familiarity_saturation:  100,
                unknown_source_urgency:  0.1,
                source_urgency:          {
                  firmware_violation: 1.0, human_direct: 0.9, direct_address: 0.8,
                  mesh_priority: 0.7, scheduled: 0.4, partner_absence: 0.2, ambient: 0.1
                },
                signal_defaults:         {
                  urgency_hint: 0.0, domain_weight: 0.5, impact_scope: 0.3,
                  reversibility: 0.5, outcome_severity: 0.3, novelty_score: 0.5
                },
                urgency_weights:         { deadline: 0.5, source: 0.3, hint: 0.2 },
                importance_weights:      { domain: 0.3, impact: 0.2, irreversibility: 0.25, severity: 0.25 }
              },
              gut:     {
                confidence_threshold: 0.5,
                memory_saturation:    10,
                confidence_weights:   { consensus: 0.6, evidence: 0.4 },
                thresholds:           {
                  alarm_urgency: 0.7, alarm_importance: 0.7, heightened_arousal: 0.7,
                  explore_novelty: 0.7, explore_familiarity: 0.3, attend_importance: 0.6, calm_arousal: 0.2
                }
              }
            },
            # Deployments may reduce the signal strengths and bonus, never reverse or amplify them.
            initiative_drive: {
              report_limit: Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::MAX_REWARD_HISTORY,
              success_signal: 1.0, failure_signal: -1.0, max_clarification_bonus: MAX_CLARIFICATION_BONUS
            },
            reappraisal:      { llm_enabled: true, max_tokens: 256 }
          }
        end
      end
    end
  end
end

# Standalone clients and Self can load Affect before host discovery.
Legion::Settings.get.load_module_settings(extensions: { agentic: { affect: Legion::Extensions::Agentic::Affect.default_settings } })
