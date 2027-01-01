---
name: documentation-discipline
description: Keep user-facing Markdown and agent guidance synchronized with each functionality change, bug fix or architecture decision; verify documentation before commit or push.
---

# Documentation discipline

Documentation belongs in the same change as implementation, not a later
cleanup. Every AGENTS.md we create must repeat this rule. Use the existing
module instructions and relevant skills to keep guidance centralized. Put
explanations and notes in Markdown, keeping code comments minimal while
preserving safety-critical comments, non-obvious invariants and attribution.

## Change checklist

1. Identify affected behavior, public commands/settings, architecture,
   compatibility and safety invariants. Read the root and affected module
   AGENTS.md plus their relevant skills. For architectural decisions,
   retain the rationale, rejected alternatives that matter and boundaries.
2. Update relevant Markdown in the same working change:
   - **README.md**: actual behavior, supported use, prerequisites, commands,
     opt-in/defaults and rollback. Remove instructions that no longer work.
   - **AGENTS.md**: updated invariants, module boundaries and the universal
     documentation rule in every new AGENTS.md.
   - **VERIFICATION.md**: exact source/revision or manifest, runtime,
     commands, results, observed failures and limitations. Clearly
     distinguish synthetic/offscreen, matching installed-runtime, and
     actual native-session tests. Record pending QA/deployment honestly.
   - **Project skills and agent context**: update applicable architecture,
     backend, interaction or release guidance, including why the changed
     boundary exists. Link to primary docs; avoid stale or conflicting
     copies. Do not add private data, user-specific paths/secrets or raw
     notification contents to project documentation.
3. Check that code and docs agree, including error paths, safe fallback,
   actual source of truth, user-visible strings/locale and current status.
   Keep comments sparse: only non-obvious invariants, safety, races or
   attribution belong next to code. Preserve required licenses/pragmas.
4. Run applicable verification from [island-test-release](../island-test-release/SKILL.md).
   Record the exact results, including failures or unavailable native
   tests. For documentation-only changes, compare tracked non-document
   blob hashes and file modes; do not claim new runtime validation.
5. Before commit **and** before push, review `git status --short`,
   `git diff --check` and the actual diff (including staged changes).
   Confirm every affected module has the documentation changes, new
   AGENTS.md repeats this rule, links resolve, older conflicting guidance
   is corrected, and the stated tests correspond to the exact candidate.
   If implementation or QA changes after review, synchronize docs again.

For release scope, authorization and isolated test/rollback constraints,
follow root AGENTS.md and the release skill. This documentation checklist
does not authorize a live desktop change or external publication.
