# How to deliver this audit

Your answer is collected as data with four fields:
- `audit`: the audit text in Markdown, from "## Findings" up to and including "## Gaps worth a new agenda item". Leave out the "Done when" and "Verdict" sections: they go in the fields below.
- `done_when`: one entry for every numbered point in the item's "Done when" list: its number, `met`, `not_met` or `cant_tell`, and the evidence in one sentence. An empty list if the material has no such list.
- `must_fix`: the number of MUST-FIX findings.
- `verdict`: `PASS` or `REVISE`.
