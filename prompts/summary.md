# Step: update the summary ({{SUMMARY_MODE}} mode)

1. Apply any answered decisions (see the house rules).
2. Rewrite SUMMARY.md as the current one-page answer to BRIEF.md's main question. Build it only from the reports in reports/ (cite them by item id) and ASSUMPTIONS.md:

       # Summary — {{PROJECT}}
       Updated {{TODAY}} | Items done: N | Open questions: N (N blocking)

       ## Current answer
       3–6 bullets.

       ## Key numbers
       | Figure | Value | From |

       ## What changed since the last summary

       ## Disagreements and open questions
       Point to DECISIONS.md ids.

       ## Confidence and biggest uncertainties

       ## Definition of done
       Each point from BRIEF.md: met / partly / not yet, with a few words why.

   Keep it to about one page. Mark anything resting on an unanswered decision as provisional.
3. In final mode, add the line "Status: ready for sign-off" under the title.
4. Finally write .loop/tmp/summary-status containing one line: "CONVERGED: yes" if every Definition-of-done point is met, or depends only on decisions or data only the user can provide; otherwise "CONVERGED: no".
