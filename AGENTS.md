# DisplayDJ

- Keep UI native and concise; let layout explain without redundant secondary labels.
- Keep default tests hardware-free using isolated temp state and injectable mocks; preserve unrelated local files.
- Preserve public CLI/HTTP envelopes, exit codes, and Full vs. Lite product separation.
- Run the `delivery-reviewer` subagent (`.agents/plugins/displaydj-review/agents/delivery-reviewer.md`) against the scoped diff before final delivery on UI, copy, product-boundary, or hardware-control changes.
