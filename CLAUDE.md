# lex-agentic-affect

The 17 modules under `Legion::Extensions::Agentic::Affect` handle emotion, motivation and reward. See the [README](README.md) for the source gems, actor intervals and verification commands, and the [gemspec](lex-agentic-affect.gemspec) for dependencies.

## Sub-Modules

| Sub-Module | Purpose |
|---|---|
| `Emotion` | Four-dimensional emotional valence/arousal, EMA momentum, gut instinct |
| `Mood` | Background mood baseline distinct from discrete emotions |
| `Appraisal` | Lazarus appraisal theory — primary/secondary appraisal of events |
| `CognitiveEmpathy` | Cognitive empathy processing |
| `Empathy` | Affective and cognitive empathy |
| `Reappraisal` | Gross process model — six emotion regulation strategies |
| `Regulation` | Regulation strategy selection and effectiveness tracking |
| `Defusion` | ACT-style cognitive defusion from difficult thoughts |
| `Contagion` | Emotional contagion spread across agent interactions |
| `SomaticMarker` | Damasio somatic marker hypothesis — gut-feeling tagging |
| `Interoception` | Internal body state signals (fatigue, tension, arousal) |
| `Flow` | Csikszentmihalyi flow state |
| `Fatigue` | Mental fatigue accumulation and recovery modeling |
| `Motivation` | Drive states — homeostatic and intrinsic motivation |
| `Reward` | Reward signal computation and prediction error |
| `Resilience` | Recovery capacity and stress inoculation |
| `Resonance` | Affective resonance patterns |

## Key Design Decisions

- Configure [Affect defaults](lib/legion/extensions/agentic/affect/settings.rb) under `extensions.agentic.affect`. Standalone scoring and hosted calls share this scope. Keep explicit zero and false values when changing a profile.
- GAIA uses `evaluate_valence` during `emotional_evaluation`. Affect tracks mental exhaustion and recovery. Homeostasis tracks cognitive resources separately.
- `Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive.call(reports:, uncertainty:, inferred:)` scores one topic using fresh drive and reward state. Replay at most 200 confirmed reports. The clarification bonus cannot exceed 0.05.
- `Legion::Extensions::Agentic::Affect::Emotion::Actor::MomentumDecay` calls `decay_momentum` on the Gut runner. Its default period is 60 seconds, configured by `emotion.momentum.interval_seconds`.
- `Legion::Extensions::Agentic::Affect::Reappraisal::Actor::AutoRegulate` calls `regulate_pending_events` every 300 seconds by default. Set `reappraisal.interval_seconds` before scheduling. Set `reappraisal.llm_enabled` to false to keep reappraisal local.
- The Regulation timer invokes `update_emotional_regulation` for maintenance. Reserve `regulate_emotion` for a live signal.

## Motivation

`Legion::Extensions::Agentic::Affect::Motivation::Runners::Motivation` reads `tick_results` for consent, prediction accuracy, trust, novel traces and pending scheduler tasks. The optional `extinction.level` from Defense supplies the survival signal. Without the level, the runner skips that update.

| Method | Key Args | Returns |
|--------|----------|---------|
| `update_motivation` | `tick_results: {}` | `{ mode:, overall_level:, intrinsic_average:, extrinsic_average:, amotivated:, burnout: }` |
| `signal_drive` | `drive:, signal:` | `{ success:, drive:, level: }` |
| `commit_to_goal` | `goal_id:, drives:` | `{ success:, goal_id:, energy: }` |
| `release_goal` | `goal_id:` | `{ success:, goal_id: }` |
| `motivation_for` | `goal_id:` | `{ goal_id:, energy: }` |
| `most_motivated_goal` | — | `{ goal_id:, energy:, drives: }` |
| `drive_status` | — | `{ drives:, mode:, overall: }` |
| `motivation_stats` | — | full stats hash |
