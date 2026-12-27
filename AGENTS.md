# Aura Farmer — Godot contributor guidance

## Product specification

The complete canonical `docs/GDD.md` is the sole product, gameplay and visual specification. Never derive new rules from a migration plan.

## Working rules

- All code, tests, technical documents, commit messages and PR descriptions must be in English.
- Use Godot 4.7.2, GDScript and the Compatibility renderer. **Current approved milestone scope:** M0 **fully polished closed Web (no backend)**, M1 **public alpha on Web and Discord Activity with operational backend and in-game requests for tester feedback**; native expansion is for evaluation at M2+. Refer to `docs/GDD.md` **V3** and `docs/GDD_DECISION_REGISTER.md`.
- Keep the existing Phaser repository intact; migrate incrementally and preserve IDs and saves.
- One scoped implementation PR at a time; report actual validation rather than assumed pass.
- M0/M1 PR acceptance requires applicable mandatory checks/tests to pass and owner approval of each scoped PR. A passing check does not automatically authorize merge, deployment, M0 visual-polish acceptance or public-alpha launch. New product decisions still require owner input.
- Do not add paid CI, paid services, automatic releases, new artwork or credentials.
- Reuse only inventoried and approved assets; no new characters in this foundation.
- Runtime validation cannot be claimed unless Godot was actually executed.

## Context Routing

For tasks requiring folder-level or cross-cutting context, consult the
[context routing index](.context-routing/index.md) and follow only relevant routes.
If the catalog has no matching route, use this guidance and the smallest necessary
source files; do not load unrelated context or references by default.
Routing is navigation only and never grants product or artistic approval.

**Proposed and inactive.** Only after verified activation of the complete cross-repository operating policy may standing authorization replace individual PR consent for scoped technical maintenance, compliant integration and protected non-production previews. The designated publisher must confirm independent review, applicable checks and safe deployment triggers. Preserve gameplay, assets, production controls, authentication and cost limits. Partial adoption grants no authority. Stop delegated automation if authority lapses.

Apply the 2026-12-27 engineering review policy independently of standing authorization. A separate non-author reviewer inspects the exact diff, tests and acceptance criteria without changing the candidate. Record actual isolation and repeat affected review on head changes. Require relevant tests and passing applicable GitHub Actions checks within included quota. Preserve specialized high-risk validation. Documentation alone requires no runtime tests or dedicated QA host.
