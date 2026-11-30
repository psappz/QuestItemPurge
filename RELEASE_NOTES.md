## 1.7.1

### Fixed
- No more Lua error "calling 'IsObjectType' on bad self (Attempt to access forbidden object …)" while QIP looks for bag buttons. Forbidden and context-restricted frames of other UI code are now skipped safely, also in `/qip hover` and the check for other characters' views. Thanks to the player who reported it with a fix.
- If anything unexpected still goes wrong while QIP looks for bag buttons, the search recovers on its own instead of stopping for the rest of the session (which could leave bag addons without markings until `/reload`).
