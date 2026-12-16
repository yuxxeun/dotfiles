// dotfiles-window: the size and place a Hyper window opens at, fitted to the screen by
// `dot apply` / `dot font-size` (config key dotfilesWindow: { width, height, x, y }).
// Installed by scripts/editors.ps1 as a local plugin (.hyper_plugins/local/dotfiles-window).
//
// It runs once per window, when the window opens. (hyper-window-size, used before, set the size
// again on every config reload and new tab, so a window resized by hand jumped back.)
'use strict';
const { BrowserWindow } = require('electron');

let app = null;
let lastSeen = null;
const sized = new WeakSet();

const read = (config) => {
  const w = config && config.dotfilesWindow;
  return w && w.width > 0 && w.height > 0 ? w : null;
};

exports.onApp = (a) => { app = a; };

exports.decorateConfig = (config) => {
  lastSeen = read(config) || lastSeen;   // only remembered here, never applied to open windows
  return config;
};

exports.onWindow = (win) => {
  if (sized.has(win)) return;
  sized.add(win);
  let w = lastSeen;
  try { w = read(app && app.config && app.config.getConfig()) || w; } catch (e) { /* older Hyper */ }
  if (!w) return;
  const width = Math.round(w.width), height = Math.round(w.height);
  const others = BrowserWindow.getAllWindows().filter((o) => o !== win && !o.isDestroyed()).length;
  if (others === 0 && Number.isFinite(w.x) && Number.isFinite(w.y)) {
    win.setBounds({ x: Math.round(w.x), y: Math.round(w.y), width, height });   // first window: centred
  } else {
    win.setSize(width, height);   // more windows: same size, Hyper staggers where they open
  }
};
