# How to deliver your changes (read this carefully)

In this run you can't edit files yourself. Instead, reply with the complete new content of every file you change, each one between these markers on lines of their own:

<<<FILE: path/to/file.md>>>
(the whole file, exactly as it should be saved)
<<<END FILE>>>

To add an entry to CHANGELOG.md, send only the new entry:

<<<APPEND: CHANGELOG.md>>>
## ... the new entry ...
<<<END APPEND>>>

Files you may change in this step: {{ALLOWED_FILES}}. Anything else is ignored. Always send a file whole, keeping every part you didn't mean to change (for example answers the user typed in DECISIONS.md); a version less than half the size of the original is rejected as truncated. Files the step asks you to write in .loop/tmp/ are sent the same way, e.g. <<<FILE: .loop/tmp/next>>>. Don't run commands. The project files you need are included above.
