/// A key the phone sends to the monitor. Each is an action on the focused
/// text field or the focused control, so it works whatever the keyboard
/// layout, without pretending to be hardware.
enum MonitorKey {
  enter,
  backspace,
  delete,
  tab,
  shiftTab,
  escape,
  left,
  right,
  up,
  down,
  home,
  end,
  selectAll,
  copy,
  cut,
  paste,
  undo,
  redo,
}
