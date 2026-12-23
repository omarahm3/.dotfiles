// tmux-style prefix. keys.json opens this with ctrl-a (mod.open:prefix); it
// takes the keyboard, runs the action of the next key and closes. Esc, any
// other key, a click elsewhere or 2 s cancels.
//
// Keys also arrive as commands: `prefix.<key>` runs <key> from MAP. keys.json
// uses that for ctrl-a twice ("mod:prefix"), and it works from a shell while
// the pill shows: herdr-app do prefix.c

import { View } from "gpui-kit";
import { h_flex } from "gpui-base";
import { run, props, closeOverlay, focused, nextCommand, theme } from "herdr";

const TIMEOUT = 2000;

const MAP = {
  "c": ["tab.new"],
  "shift-x": ["tab.close"],
  "shift-t": ["tab.rename"],
  "n": ["tab.next"],
  "shift-o": ["space.new"],
  "shift-q": ["space.close"],
  "shift-w": ["space.rename"],
  "p": ["mod.open", { name: "picker" }],
  "h": ["pane.go", { direction: "left" }],
  "j": ["pane.go", { direction: "down" }],
  "k": ["pane.go", { direction: "up" }],
  "l": ["pane.go", { direction: "right" }],
  "v": ["pane.split", { direction: "right" }],
  "%": ["pane.split", { direction: "right" }],
  "-": ["pane.split", { direction: "down" }],
  "\"": ["pane.split", { direction: "down" }],
  "x": ["pane.close"],
  "z": ["pane.zoom"],
  "shift-p": ["pane.rename"],
  "tab": ["agent.next"],
  "shift-tab": ["agent.prev"],
  "b": ["layout.toggle", { id: "sidebar" }],
  "?": ["app.help"],
  "s": ["app.settings"],
};
for (let i = 1; i <= 9; i++) {
  MAP[`${i}`] = ["tab.select", { index: i }];
  // Shift+5 is the same keypress as %, which splits; ctrl-5 shows space 5.
  if (i !== 5) MAP[`shift-${i}`] = ["space.select", { index: i }];
}

// macOS may report a shifted key as its character ("!") or as shift + key.
const SHIFTED = {
  "!": "shift-1", "@": "shift-2", "#": "shift-3", "$": "shift-4", "^": "shift-6",
  "&": "shift-7", "*": "shift-8", "(": "shift-9",
  "shift-5": "%", "shift-'": "\"", "shift-/": "?",
};

function spell(e) {
  const m = e.modifiers;
  if (m.control || m.alt || m.platform) return e.keystroke;
  let key = e.key;
  let shift = m.shift;
  if (/^[A-Z]$/.test(key)) { key = key.toLowerCase(); shift = true; }
  // A character that already needs Shift carries it in its spelling.
  if (/^[!@#$%^&*("?]$/.test(key)) shift = false;
  const name = shift ? `shift-${key}` : key;
  return SHIFTED[name] ?? name;
}

export default class Prefix extends View {
  init(_props, cx) {
    this.terminal = focused()?.terminal ?? null;
    this.handle = cx.focus_handle();
    this.handle.focus();
    cx.timer.after(TIMEOUT, () => this.leave());
    cx.spawn(async () => {
      for (;;) this.press(await nextCommand());
    });
  }

  leave() {
    if (this.left) return false;
    this.left = true;
    const id = props()?.overlay;
    if (id) closeOverlay(id);
    return true;
  }

  press(key) {
    if (!this.leave()) return;
    if (key === "ctrl-a") {
      if (this.terminal) run("terminal.send_key", { keys: "ctrl-a", terminal: this.terminal });
      return;
    }
    const action = Object.hasOwn(MAP, key) ? MAP[key] : null;
    if (action) run(action[0], action[1] ?? {});
  }

  render() {
    const t = theme();
    return h_flex()
      .id("prefix")
      .track_focus(this.handle)
      .on_key_down((e, cx) => {
        cx.stop_propagation();
        // Ctrl-A still held from entering the mode.
        if (!e.is_held) this.press(spell(e));
      })
      .size_full()
      .items_center()
      .justify_center()
      .rounded(13)
      .border_1()
      .border_color(t.accent)
      .bg(t.popover)
      .text_size(11)
      .font_semibold()
      .text_color(t.accent)
      .child("PREFIX");
  }
}
