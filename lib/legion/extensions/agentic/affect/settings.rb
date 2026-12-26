# frozen_string_literal: true

require 'legion/settings'
require 'legion/settings/helper'

module Legion
  module Extensions
    module Agentic
      module Affect
        # Resolve the gem scope even when a nested runner is mixed into a GAIA host.
        extend Legion::Settings::Helper

        # No profile may amplify clarification beyond 5% or replay more than
        # 200 reports in a single decision. Reward retention is independent.
        CLARIFICATION_BONUS_CEILING = 0.05
        INITIATIVE_REPORT_CEILING = 200

        def self.default_settings(**)
          {
            emotion:          emotion_defaults,
            empathy:          { interval_seconds: 300 },
            fatigue:          { interval_seconds: 60 },
            flow:             { interval_seconds: 30 },
            interoception:    { interval_seconds: 60 },
            mood:             { interval_seconds: 60 },
            regulation:       { interval_seconds: 60 },
            resilience:       { interval_seconds: 120 },
            somatic_marker:   { interval_seconds: 30 },
            # Deployments may reduce the signal strengths and bonus, never reverse or amplify them.
            initiative_drive: {
              report_limit: INITIATIVE_REPORT_CEILING,
              success_signal: 1.0, failure_signal: -1.0, max_clarification_bonus: CLARIFICATION_BONUS_CEILING
            },
            motivation:       {
              initial_level: 0.5, drive_alpha: 0.1, satisfaction_threshold: 0.6, decay_rate: 0.02,
              approach_threshold: 0.6, avoidance_threshold: 0.3, burnout_threshold: 0.15, amotivation_threshold: 0.2,
              burnout_ticks: 10, max_goals: 50
            },
            reward:           {
              source_weights: {
                prediction_accuracy: 0.20, curiosity_resolved: 0.15, goal_achieved: 0.20, social_approval: 0.10,
                flow_state: 0.10, error_avoidance: 0.10, novelty_encounter: 0.10, homeostatic_balance: 0.05
              },
              average_alpha: 0.15, prediction_alpha: 0.1, learning_threshold: 0.05,
              history_limit: 200, domain_history_limit: 50, recent_limit: 20, temporal_discount: 0.95,
              momentum_window: 10, trend_minimum: 5, trend_threshold: 0.05, volatility_minimum: 3,
              error_cutoffs: { large_positive: 0.3, positive: 0.1, neutral: -0.05, negative: -0.3 },
              anhedonia_threshold: -0.3, euphoria_threshold: 0.7
            },
            resonance:        { vigilance: 0.7, max_categories: 200, learning_rate: 0.2 },
            reappraisal:      {
              llm_enabled: true, max_tokens: 256, most_regulated_limit: 5, report_limit: 3,
              max_events: 300, max_reappraisals: 500, interval_seconds: 300, negative_valence_threshold: -0.3,
              high_intensity_threshold: 0.7, highly_negative_threshold: -0.6, difficulty_multiplier: 0.5, intensity_reduction: 0.5,
              strategy_effectiveness: {
                reinterpretation: 0.25, distancing: 0.15, benefit_finding: 0.20,
                normalizing: 0.12, perspective_taking: 0.18, temporal_distancing: 0.10
              }
            }
          }
        end

        def self.emotion_defaults(**)
          {
            baseline:                { initial_mean: 0.5, initial_stddev: 0.25, minimum_stddev: 0.1, alpha: 0.05 },
            momentum:                { alpha: 0.3, history_limit: 100, interval_seconds: 60 },
            attention:               { weights: { urgency: 0.4, importance: 0.35, novelty: 0.25 }, multiplier: 0.3 },
            partner_absence:         { base_importance: 0.4, importance_scale: 0.1, max_importance: 0.7, novelty: 0.1, familiarity: 0.8 },
            knowledge_vulnerability: { urgency_boost: 0.3, critical_multiplier: 1.5, domain_weight: 0.6, impact_scope: 0.5, novelty_score: 0.3 },
            valence:                 {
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
            gut:                     {
              confidence_threshold: 0.5,
              min_support:          2,
              memory_saturation:    10,
              confidence_weights:   { consensus: 0.6, evidence: 0.4 },
              thresholds:           {
                alarm_urgency: 0.7, alarm_importance: 0.7, heightened_arousal: 0.7,
                explore_novelty: 0.7, explore_familiarity: 0.3, attend_importance: 0.6, calm_arousal: 0.2
              }
            }
          }
        end
        private_class_method :emotion_defaults
      end
    end
  end
end

# Standalone clients and Self can load Affect before host discovery.
Legion::Settings.get.load_module_settings(extensions: { agentic: { affect: Legion::Extensions::Agentic::Affect.default_settings } })
