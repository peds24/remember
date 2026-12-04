# Stage 8: Intermediate Zoom Out (comics)

*   **Target:** [comics.md](../../comics.md), full file (not edited since stages 5-7)
*   **Context:** v1-core.md, decisions.md, longbox-README.md, and the stage 5-7 reports
*   **Reviewer:** egm-zoom-out (completed)
*   **Date:** 2026-12-04

**Verdict: approve with changes. No Blockers.** Most requested fixes are
either cheap fixes to real contradictions or bloat. The shared Blocker
(ST1/D1) should drop to Major and become edits to v1-core's existing NFR and
Risks sections, not new sections here.

## 1. Needed (real contradictions or gaps, cheap to fix)

*   **IZ1 (Major). One next-issue trigger:** saving a stopping point (accepting the issue in the footer, or a mark). Add one sentence each for where the result shows: the entry view banner, one line in the command bar, and the overview's existing "Next: #N" line. Covers Z2, CP2, D2, ST6.
*   **IZ2 (Major). Drop "refresh before checking".** Run `NextIssueCheck` on the cached list right away. Refresh only on actions that already exist (overview open when the list is over a day old, the Refresh button, adding a series), with its own longer deadline, off the critical path. Settles IC2, most of D8 and CP11, Z3's 8 s wait, and the keychain-prompt-on-background-refresh question. No background or launch refresh, no incremental merge, no Retry-After state.
*   **IZ3 (Major). Store the label and Metron ID, and compute the position when read** (Z1, IC1, D13). This also removes most of D5, and Alternative E's reason needs rewording.
*   **IZ4 (Major). Keep the command bar a text box** (Z3, D18): `mark <book>` with no page does nothing, a series mark shows one line from the cached list, and there's no 3 s prompt.
*   **IZ5 (Major). Resuming a stopped series** (D4): scanning or searching a stopped series offers "Resume", which reopens the newest Reading (like Undo finish/stop). Add CUJ 7 and a manual check M10.
*   **IZ6 (Major, cheap). One rule for a suggested issue** (CP1, S3, D3), and fix the matching line in decisions.md.
*   **One-sentence fixes:**
    *   Finish vs Stop reading (CP4, S5): pick one rule.
    *   A 12-digit UPC with several results shows them for picking (CP6, D9).
    *   `mark <series>` with no issue and no list asks for the issue (CP5).
    *   Back/forward and `remember` skip marks (D7).
    *   A catch-up note about an older issue moves the spot back. Accept it as a known limit (decisions.md keeps "newest stopping point") (D6).
    *   A keychain Deny is treated as no login (D12).
    *   Fix the build-order prose (CP3).
    *   A 429 on a UPC uses the existing "falls back to adding by hand" (CP12).

## 2. Bloat for a one-person app (reject or shrink)

*   **ST1/D1 → Major, shrunk.** Add 3-4 bullets to C25: update v1-core's NFRs ("only book lookups", "No accounts", the 16 s worst case) and add risk rows for Metron down or 429, keychain prompts after updates (already accepted), and the login ending up in fixtures. No separate Risks table here. "Stale positions" goes away with IZ3. The dev store is moot, since the on-disk store first appears in v1-core step 4.
*   **D8/IC4 rate-limit budgets and cool-downs:** keep only a "Metron is busy" message on a 429.
*   **IC2 background, launch, and incremental refresh:** premature. IZ2 covers it.
*   **D12 log scrubbing:** RememberKit has no logging, and `LookupError` never carries a URL or header (checked in `HTTPClient.swift`). Say so in one line. **Keep:** turn the fixture check into a test that fails on `Authorization` or `key=`.
*   **CP7 glossary:** one line linking to v1-core is enough.
*   **ST4 guard table:** a three-bullet list under Required progress.
*   **ST3 diagram:** only mark the new components and add the credentials arrow to Google.
*   **ST2/D14/D17 uniform alternatives:** link each to decisions.md, and cut instead (D repeats v1-core's G, N repeats the drafting call, merge L and M).
*   **D11 series linking and possible-match rules:** YAGNI.
*   **IC3 self-signed certificate:** a v1-core release decision. Future Improvements at most.
*   **IC5 Metron trade data:** unverified. Leave out.
*   **D20 non-US barcodes:** title search fallback is fine.
*   **ST8, ST12, ST15, S19:** fix term drift only within a sentence. The rest is ceremony.
*   **Apply (near-zero cost):** S1, S2, S6, S7, CP8, CP15, D19.

## 3. Earlier zoom-out nits that still stand (they shrink the doc)

Z9 (delete the signatures from the Lookup section, which fixes CP10), Z4,
Z6, Z7, Z8, Z10, Z5.

## 4. Still missing at scope level

*   v1-core NFR and Risks updates in C25 (Major).
*   CUJ 7 stop/resume (Major).
*   A Future Improvements list for the deferred items: camera scanning, the self-signed certificate, and trades marking issues read (Nit).

Applied as above, the doc gets slightly shorter and every real contradiction
is closed.
