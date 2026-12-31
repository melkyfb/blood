# Freestanding fork language policy

Status: normative

English is the default working language for all project-owned changes in
`melkyfb/blood`'s freestanding development, including
`feature/freestanding-target` and follow-up branches.

- Write README files, documentation, architecture decisions (ADRs), plans,
  design notes, source comments and new code identifiers in clear English.
- Write technical diagnostics, CLI help, logs, error messages and test
  descriptions in English by default.
- Use English for new commit subjects and bodies, pull request titles and
  descriptions, issue reports, and engineering discussions in this fork.
- Human and automated contributors must follow this policy for all
  new or modified project-owned material. Review changes for compliance
  before merging; translate existing Portuguese prose when editing it.

This policy does not require rewriting existing Git history, imported upstream
material, legal notices, protocol identifiers, stable paths or public API
names. Preserve upstream localized documentation, deliberate Unicode and
locale test fixtures, quoted text, user-provided data and translations.
Do not replace or damage supported non-English input or output.

This is a fork-specific standard, not a change to anomalyco/blood's contribution
rules. Follow the existing [repository instructions](../../AGENTS.md) for
upstream compatibility, implementation and review.
