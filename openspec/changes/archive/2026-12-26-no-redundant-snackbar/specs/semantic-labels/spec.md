## MODIFIED Requirements

### Requirement: Long-press copy gestures expose labeled custom actions

Each long-press-to-copy gesture outside the worksheet — the About screen's copyable rows and the unit entry detail's copyable definition — SHALL expose the copy action to assistive technology as a labeled `CustomSemanticsAction` (e.g. "Copy version", "Copy definition"), so the action is discoverable in TalkBack's actions menu and VoiceOver's rotor.  Invoking the custom action SHALL have the same effect as the long press, including the confirmation defined in the `copy-confirmation` capability.  The long-press gesture itself SHALL remain unchanged.

(The worksheet value-cell copy action is specified in the `worksheet-ui`
capability.)

#### Scenario: About screen copy action discoverable

- **WHEN** assistive technology inspects a copyable About screen row
- **THEN** a labeled custom semantics action is exposed, and invoking it copies
  the row's value to the clipboard

#### Scenario: Unit detail copy action discoverable

- **WHEN** assistive technology inspects the copyable definition text on the
  unit entry detail page
- **THEN** a labeled custom semantics action is exposed, and invoking it copies
  the definition to the clipboard
