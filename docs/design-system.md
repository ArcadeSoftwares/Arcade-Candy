# Arcade Crystal — Liquid Glass Design System

Visual tokens for **Arcade Crystal** to keep all shell surfaces, compositor rules, and greeter views cohesive.

## 1. Surfaces & Glassmorphism

- **Primary Dark Glass:** `rgba(16, 18, 26, 0.68)`
- **Elevated Popover Glass:** `rgba(24, 27, 38, 0.78)`
- **Specular Border (1px):** `rgba(255, 255, 255, 0.14)`
- **Inner Highlight:** `rgba(255, 255, 255, 0.06)`
- **Hyprland Blur:** `enabled = true`, `size = 8`, `passes = 3`, `vibrancy = 0.20`, `new_optimizations = true`

## 2. Color Palette

- **Primary Text:** `#F5F7FA`
- **Secondary Text:** `#9CA3AF`
- **Muted / Disabled:** `#6B7280`
- **Primary Accent (Arcade Cyan):** `#00E5FF`
- **Secondary Accent (Electric Purple):** `#C77DFF`
- **Semantic:** Success `#39FF14` · Warning `#FBBF24` · Danger `#FF2D55`

## 3. Geometry & Spacing

- **Window Corner Radius:** `14px`
- **Panel / Pill Radius:** `16px` (or `9999px` for status pills)
- **Window Gaps:** `8px` inner / `12px` outer
- **Top Bar Height:** `30px`

## 4. Typography

- **UI Font:** `Inter` (or `SF Pro Display` / `Noto Sans`)
- **Monospace:** `JetBrainsMono Nerd Font`

## 5. Motion

- **Bezier:** `crystal, 0.22, 1.0, 0.36, 1.0`
- **Duration:** `200–250ms` for windows, workspaces, and shell popovers (snappy, damped, zero bounce).
