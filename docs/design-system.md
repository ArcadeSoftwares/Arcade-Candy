# Arcade Candy — Liquid Glass Design System

Visual tokens for **Arcade Candy** to keep desktop borders, liquid-edge drawers, dock, lockscreen, and greeter views cohesive while remaining lightweight on 2 GB RAM hardware.

## 1. Surfaces & Wallpaper-Matched Palette

- **Solid Frame / Liquid Surface:** `#1D1114` (dark sunset-mahogany matched to default wallpaper) / `#241418`
- **Translucent Glass Surface:** `#E81D1114`
- **Interactive Pill Background:** `#22FFFFFF` (hover `#38FFFFFF`)
- **Subtle Rim / Specular Border:** `#29FFFFFF` · Accent rim `#33F59E0B`
- **Accent:** `#F59E0B` (warm amber-gold) · Soft accent `#33F59E0B`
- **Text:** Primary `#FFF8F0` · Muted `#D6C2B8`
- **Semantic:** Success `#4ADE80` · Warning `#FBBF24` · Danger `#F87171` / `#4D991B1B`

## 2. Geometry, Borders & Gaps

- **Screen Outer Border:** `8px` solid edge strips (`#1D1114`) with `18px` concave `Shape` `CornerFillet` inner curves.
- **Maximized Window Gap:** `3px` transparent inset (`11px` side/bottom strips, `35px` top bar = `32px` bar + `3px` gap) so desktop wallpaper stays visible around maximized windows.
- **Window Corner Radius:** `14px` (enforced for GTK3/GTK4 via `~/.config/gtk-{3.0,4.0}/gtk.css` with `overflow: hidden` and Firefox `widget.gtk.rounded-bottom-corners.enabled`).
- **Top Bar Height:** `32px` (Mac/KDE-style menu bar: Plymouth white logo + clean active app name, centered hover-expanding clock, right status cluster).
- **Dock & Drawers:** `22px` pill dock radius (`12px` icon tile radius), `18–22px` liquid-edge drawer radius merged seamlessly into the top bar / bottom edge via `CornerFillet`.

## 3. Typography

- **UI Font:** `SF Pro Display` → `SF Pro Text` → `Inter` (`inter-font`) → `Noto Sans` (GTK `org.gnome.desktop.interface font-name 'Inter 10'`).
- **Monospace:** `JetBrainsMono Nerd Font`

## 4. Motion & 2 GB RAM Performance Budget

- **Compositor (`wayfire.ini`):** `squeezimize` (Magic Lamp) minimize/restore targeted to dock icon `setRectangle`, `zoom` open/close (`duration = 400`, `startup_duration = 350`), `wobbly` disabled for crisp low-RAM responsiveness.
- **Shell Drawers:** `200–220ms` `Easing.OutCubic` / `InOutCubic` using GPU `Translate.y` + `opacity` (and dynamic `height` on the bottom-edge launcher).
- **Low-Overhead Rendering:** Zero offscreen MSAA FBOs on `VectorIcon`, `Shape`-based `CornerFillet`s (no `Canvas` allocations), lazy launcher indexing, and gated lockscreen timers (`lock.locked` only).
