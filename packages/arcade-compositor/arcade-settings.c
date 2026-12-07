#include <adwaita.h>
#include <gtk/gtk.h>
#include <json-glib/json-glib.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define IPC_TARGET "/etc/arcade-candy/desktop/shell.qml"
#define SYSTEM_ICONS_DIR "/etc/arcade-candy/desktop/system_icons"

static GtkWidget *arcade_system_icon(const char *name, int size) {
    if (!name || !*name) return gtk_image_new();
    g_autofree char *png_path = g_strdup_printf("%s/%s.png", SYSTEM_ICONS_DIR, name);
    if (g_file_test(png_path, G_FILE_TEST_EXISTS)) {
        GtkWidget *img = gtk_image_new_from_file(png_path);
        gtk_image_set_pixel_size(GTK_IMAGE(img), size);
        return img;
    }
    g_autofree char *svg_path = g_strdup_printf("%s/%s.svg", SYSTEM_ICONS_DIR, name);
    g_autofree char *svg_data = NULL;
    gsize svg_len = 0;
    if (g_file_test(svg_path, G_FILE_TEST_EXISTS) && g_file_get_contents(svg_path, &svg_data, &svg_len, NULL)) {
        gboolean is_dark = adw_style_manager_get_dark(adw_style_manager_get_default());
        const char *target_hex = is_dark ? "#ffffff" : "#181416";
        g_autoptr(GString) buf = g_string_new(svg_data);
        const char *tokens[] = {"currentColor", "currentcolor", "#ffffff", "#FFFFFF", "#fff", "#FFF", "rgb(255, 255, 255)", "rgb(255,255,255)"};
        if (is_dark) {
            g_string_replace(buf, "currentColor", target_hex, 0);
            g_string_replace(buf, "currentcolor", target_hex, 0);
        } else {
            for (guint t = 0; t < G_N_ELEMENTS(tokens); t++)
                g_string_replace(buf, tokens[t], target_hex, 0);
        }
        g_autoptr(GdkPixbufLoader) loader = gdk_pixbuf_loader_new_with_type("svg", NULL);
        if (loader) {
            gdk_pixbuf_loader_set_size(loader, size * 2, size * 2);
            if (gdk_pixbuf_loader_write(loader, (const guchar *)buf->str, buf->len, NULL) &&
                gdk_pixbuf_loader_close(loader, NULL)) {
                GdkPixbuf *pb = gdk_pixbuf_loader_get_pixbuf(loader);
                if (pb) {
                    int w = gdk_pixbuf_get_width(pb);
                    int h = gdk_pixbuf_get_height(pb);
                    int rs = gdk_pixbuf_get_rowstride(pb);
                    GdkMemoryFormat fmt = gdk_pixbuf_get_has_alpha(pb) ? GDK_MEMORY_R8G8B8A8 : GDK_MEMORY_R8G8B8;
                    g_autoptr(GBytes) px_bytes = g_bytes_new(gdk_pixbuf_get_pixels(pb), (gsize)rs * (gsize)h);
                    g_autoptr(GdkTexture) tex = gdk_memory_texture_new(w, h, fmt, px_bytes, (gsize)rs);
                    GtkWidget *img = gtk_image_new_from_paintable(GDK_PAINTABLE(tex));
                    gtk_image_set_pixel_size(GTK_IMAGE(img), size);
                    return img;
                }
            }
        }
    }
    GtkWidget *fallback = gtk_image_new_from_icon_name(name);
    gtk_image_set_pixel_size(GTK_IMAGE(fallback), size);
    return fallback;
}

typedef struct {
    const char *id;
    const char *label;
    const char *icon;
    const char *section;
} PageDef;

static const PageDef PAGES[] = {
    {"quick", "Quick Settings", "settings", NULL},
    {"input", "Mouse & Touchpad", "mouse", "Input & Output"},
    {"sound", "Sound", "volume", "Input & Output"},
    {"displays", "Display & Monitor", "display", "Input & Output"},
    {"bluetooth", "Bluetooth", "bluetooth", "Connected Devices"},
    {"wifi", "Wi-Fi & Internet", "wifi", "Networking"},
    {"appearance", "Appearance & Style", "palette", "Appearance & Style"},
    {"wallpaper", "Wallpaper", "wallpaper", "Appearance & Style"},
    {"animations", "Animations", "play", "Appearance & Style"},
    {"dock", "Desktop & Dock", "dock", "Workspace"},
    {"lockscreen", "Screen Locking", "lock", "Security & Privacy"},
    {"datetime", "Date & Time", "clock", "Language & Time"},
    {"users", "Users & Accounts", "user", "System"},
    {"about", "About this System", "about", "System"},
    {"power", "Session & Power", "power", "System"},
};

typedef struct {
    int hue;
    const char *hex;
    const char *name;
} AccentDef;

static const AccentDef ACCENTS[] = {
    {211, "#0A84FF", "Blue"},
    {270, "#AF52DE", "Purple"},
    {330, "#FF2D55", "Pink"},
    {38, "#FF9500", "Orange"},
    {142, "#34C759", "Green"},
    {215, "#8E8E93", "Slate"},
};

static const int CURSOR_SIZES[] = {16, 24, 32, 48, 64};
static const char *const KB_LAYOUTS[] = {"us", "gb", "de", "fr", "es", "in", "jp"};
static const char *const KB_LABELS[] = {"English (US)", "English (UK)", "German", "French", "Spanish", "English (India)", "Japanese"};
static const double SCALE_VALS[] = {1.0, 1.25, 1.5, 1.75, 2.0};
static const char *const SCALE_LABELS[] = {"100%", "125%", "150%", "175%", "200%"};
static const char *const MIN_ANIMS[] = {"squeezimize", "zoom", "fade", "none"};
static const char *const MIN_ANIM_LABELS[] = {"Squeezimize (Magic Lamp)", "Zoom", "Fade", "None"};
static const char *const OPEN_ANIMS[] = {"zoom", "fade", "fire", "none"};
static const char *const OPEN_ANIM_LABELS[] = {"Zoom", "Fade", "Fire", "None"};

typedef struct {
    const char *id;
    const char *label;
} VisOption;

static const VisOption VIS_OPTIONS[] = {
    {"always", "Always"},
    {"autohide", "Auto Hide"},
    {"dodge", "Dodge"},
    {"below", "Below"},
};

typedef struct {
    AdwApplicationWindow *win;
    AdwWindowTitle *content_title;
    AdwNavigationPage *content_page;
    GtkStack *stack;
    GtkListBox *sidebar_list;
    GtkListBoxRow *page_rows[G_N_ELEMENTS(PAGES)];

    /* Theme state */
    gboolean is_dark;
    gboolean dynamic_theme;
    int custom_hue;

    char *active_wallpaper;
    gboolean has_custom_wallpaper;
    char *active_lock_wallpaper;
    char *wallpaper_target;
    char *dock_align;
    char *dock_width_mode;
    char *dock_visibility;
    gboolean dock_translucent;
    gboolean dock_floating;
    gboolean dock_magnify;
    int dock_icon_size;
    double anim_scale;
    gboolean use_24h;
    char *desktop_icon_size;
    char *desktop_sort;
    gboolean natural_scroll;
    gboolean tap_to_click;
    char *kb_layout;
    gboolean wobbly_windows;
    double wobbly_spring;
    double wobbly_friction;
    double cursor_speed;
    int cursor_size;

    char *current_user;
    char *cpu_text;
    char *ram_text;
    int brightness_pct;
    gboolean wifi_enabled;
    gboolean bt_powered;
    char *system_kernel;
    char *system_cpu;
    char *mem_total_str;
    char *dmi_vendor;
    char *dmi_product;
    char *gpu_name;

    GPtrArray *wallpapers;
    GPtrArray *wifi_ssids;
    GArray *wifi_active;

    /* Display modes */
    char *display_output;
    GPtrArray *display_modes; /* strings like "1920x1080@60.00Hz" */
    int current_mode_idx;
    int current_scale_idx;

    char *wallpapers_sig;
    char *wifi_sig;
    gboolean syncing;
    gboolean poll_in_flight;
    gint64 suppress_ipc_until;
    char *min_anim;
    char *open_anim;
    char *initial_page;

    /* Quick Settings widgets */
    GtkToggleButton *q_btn_light;
    GtkToggleButton *q_btn_dark;
    GtkToggleButton *q_btn_custom;
    GtkScale *q_anim_scale;
    GtkLabel *q_anim_lbl;

    /* Appearance widgets */
    GtkToggleButton *btn_light;
    GtkToggleButton *btn_dark;
    GtkToggleButton *btn_custom;
    GtkButton *accent_btns[G_N_ELEMENTS(ACCENTS)];

    /* Animations widgets */
    GtkScale *anim_slider;
    GtkLabel *anim_val_lbl;
    AdwSwitchRow *wobbly_sw;
    GtkScale *wobbly_spring_slider;
    GtkLabel *wobbly_spring_lbl;
    GtkScale *wobbly_fric_slider;
    GtkLabel *wobbly_fric_lbl;
    AdwComboRow *min_anim_row;
    AdwComboRow *open_anim_row;

    /* Wi-Fi & BT */
    AdwSwitchRow *wifi_sw;
    AdwPreferencesGroup *wifi_net_group;
    GPtrArray *wifi_net_rows;
    AdwSwitchRow *bt_sw;

    /* Wallpaper */
    GtkToggleButton *wp_btn_desktop;
    GtkToggleButton *wp_btn_lock;
    GtkFlowBox *wp_flow;

    /* Dock */
    GtkToggleButton *vis_btns[G_N_ELEMENTS(VIS_OPTIONS)];
    GtkToggleButton *align_btns[3];
    AdwSwitchRow *dock_merged_sw;
    AdwSwitchRow *dock_glass_sw;
    AdwSwitchRow *dock_mag_sw;
    GtkScale *dock_size_slider;
    AdwActionRow *dock_size_row;

    /* Sound */
    GtkScale *vol_slider;
    GtkLabel *vol_lbl;
    GtkToggleButton *mute_btn;

    /* Displays */
    AdwComboRow *disp_res_row;
    AdwComboRow *disp_scale_row;
    AdwActionRow *disp_out_row;
    GtkScale *bright_slider;
    GtkLabel *bright_lbl;

    /* Input */
    AdwSwitchRow *nat_scroll_sw;
    AdwSwitchRow *tap_click_sw;
    GtkScale *cursor_speed_slider;
    GtkLabel *cursor_speed_lbl;
    AdwComboRow *cursor_size_row;
    AdwComboRow *kb_layout_row;

    /* Lock / Date */
    AdwSwitchRow *clock_24_sw;
    AdwActionRow *lock_row;

    /* About */
    AdwActionRow *about_user_row;
    AdwActionRow *about_kernel_row;
    AdwActionRow *about_cpu_row;
    AdwActionRow *about_mem_row;
    AdwActionRow *about_gpu_row;
    AdwActionRow *about_hw_row;
    AdwActionRow *about_load_row;

    /* Users & Accounts */
    AdwAvatar *user_avatar;
    AdwActionRow *user_profile_row;
    AdwPreferencesGroup *users_list_group;
    GPtrArray *user_rows;
    AdwEntryRow *new_user_fullname;
    AdwEntryRow *new_user_name;
    AdwComboRow *new_user_role;
    AdwPasswordEntryRow *new_user_pass;
    AdwPasswordEntryRow *new_user_confirm;
    AdwActionRow *new_user_status_row;
} AppCtx;

static void spawn_argv(const char *const *argv) {
    GError *err = NULL;
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_NONE, &err);
    if (!proc && err) g_clear_error(&err);
}

static void qs_call(const char *const *args, int nargs) {
    const char *argv[16];
    int i = 0;
    argv[i++] = "qs";
    argv[i++] = "ipc";
    argv[i++] = "-p";
    argv[i++] = IPC_TARGET;
    argv[i++] = "call";
    argv[i++] = "arcade-settings";
    for (int j = 0; j < nargs && i < 15; j++) argv[i++] = args[j];
    argv[i] = NULL;
    spawn_argv(argv);
}

static void set_str(char **dst, const char *val) {
    g_free(*dst);
    *dst = g_strdup(val ? val : "");
}

/* Read one-line sysfs/proc file helper */
static char *read_trimmed_file(const char *path) {
    g_autofree char *raw = NULL;
    if (!g_file_get_contents(path, &raw, NULL, NULL) || !raw) return NULL;
    g_strstrip(raw);
    return raw[0] ? g_steal_pointer(&raw) : NULL;
}

static void probe_local_hardware(AppCtx *ctx) {
    /* Memory from /proc/meminfo */
    g_autofree char *meminfo = NULL;
    if (g_file_get_contents("/proc/meminfo", &meminfo, NULL, NULL) && meminfo) {
        char *line = strstr(meminfo, "MemTotal:");
        if (line) {
            unsigned long kb = 0;
            if (sscanf(line, "MemTotal: %lu kB", &kb) == 1) {
                double gib = (double)kb / (1024.0 * 1024.0);
                g_free(ctx->mem_total_str);
                ctx->mem_total_str = g_strdup_printf("%.1f GiB", gib);
            }
        }
    }
    char *v = read_trimmed_file("/sys/class/dmi/id/sys_vendor");
    if (v) { g_free(ctx->dmi_vendor); ctx->dmi_vendor = v; }
    char *p = read_trimmed_file("/sys/class/dmi/id/product_name");
    if (p) { g_free(ctx->dmi_product); ctx->dmi_product = p; }
}

/* Update key=value inside a [section] of ~/.config/wayfire.ini */
static void update_wayfire_ini(const char *section, const char *key, const char *value) {
    g_autofree char *cfg_path = g_build_filename(g_get_user_config_dir(), "wayfire.ini", NULL);
    g_autofree char *contents = NULL;
    if (!g_file_get_contents(cfg_path, &contents, NULL, NULL)) {
        if (!g_file_get_contents("/etc/xdg/wayfire/wayfire.ini", &contents, NULL, NULL))
            return;
        g_mkdir_with_parents(g_get_user_config_dir(), 0755);
    }

    g_autofree char *sec_hdr = g_strdup_printf("[%s]", section);
    g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
    GString *out = g_string_new("");
    gboolean in_sec = FALSE;
    gboolean found_sec = FALSE;
    gboolean replaced = FALSE;
    gsize key_len = strlen(key);

    for (int i = 0; lines[i] != NULL; i++) {
        char *line = lines[i];
        g_autofree char *trimmed = g_strdup(line);
        g_strstrip(trimmed);

        if (trimmed[0] == '[') {
            if (in_sec && !replaced) {
                g_string_append_printf(out, "%s = %s\n", key, value);
                replaced = TRUE;
            }
            in_sec = (g_strcmp0(trimmed, sec_hdr) == 0);
            if (in_sec) found_sec = TRUE;
            g_string_append_printf(out, "%s\n", line);
            continue;
        }

        if (in_sec && g_str_has_prefix(trimmed, key)) {
            const char *rest = trimmed + key_len;
            while (*rest == ' ' || *rest == '\t') rest++;
            if (*rest == '=') {
                g_string_append_printf(out, "%s = %s\n", key, value);
                replaced = TRUE;
                continue;
            }
        }
        if (lines[i + 1] != NULL || trimmed[0] != '\0') {
            g_string_append_printf(out, "%s\n", line);
        }
    }

    if (in_sec && !replaced) {
        g_string_append_printf(out, "%s = %s\n", key, value);
    } else if (!found_sec) {
        g_string_append_printf(out, "\n%s\n%s = %s\n", sec_hdr, key, value);
    }

    g_file_set_contents(cfg_path, out->str, -1, NULL);
    g_string_free(out, TRUE);
}

/* Enable or disable a plugin in [core] plugins = ... of ~/.config/wayfire.ini */
static void set_wayfire_plugin(const char *plugin, gboolean enabled) {
    g_autofree char *cfg_path = g_build_filename(g_get_user_config_dir(), "wayfire.ini", NULL);
    g_autofree char *contents = NULL;
    if (!g_file_get_contents(cfg_path, &contents, NULL, NULL)) {
        if (!g_file_get_contents("/etc/xdg/wayfire/wayfire.ini", &contents, NULL, NULL))
            return;
    }

    g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
    g_autofree char *cur_plugins = NULL;
    gboolean in_core = FALSE;
    for (int i = 0; lines[i] != NULL; i++) {
        g_autofree char *t = g_strdup(lines[i]);
        g_strstrip(t);
        if (t[0] == '[') {
            in_core = (g_strcmp0(t, "[core]") == 0);
            continue;
        }
        if (in_core && g_str_has_prefix(t, "plugins")) {
            char *eq = strchr(t, '=');
            if (eq) {
                cur_plugins = g_strdup(eq + 1);
                g_strstrip(cur_plugins);
                break;
            }
        }
    }
    if (!cur_plugins) {
        cur_plugins = g_strdup(
            "animate autostart command decoration foreign-toplevel grid move place resize "
            "session-lock switcher vswitch window-rules wm-actions wobbly");
    }

    g_auto(GStrv) tokens = g_strsplit_set(cur_plugins, " \t", -1);
    GString *next = g_string_new("");
    gboolean found = FALSE;
    for (int i = 0; tokens[i] != NULL; i++) {
        if (!tokens[i][0]) continue;
        if (g_strcmp0(tokens[i], plugin) == 0) {
            found = TRUE;
            if (!enabled) continue;
        }
        if (next->len > 0) g_string_append_c(next, ' ');
        g_string_append(next, tokens[i]);
    }
    if (enabled && !found) {
        if (next->len > 0) g_string_append_c(next, ' ');
        g_string_append(next, plugin);
    }
    update_wayfire_ini("core", "plugins", next->str);
    g_string_free(next, TRUE);
}

static void apply_state(AppCtx *ctx);
static void refresh_wallpapers(AppCtx *ctx);
static void refresh_wifi_networks(AppCtx *ctx);

static void navigate_to(AppCtx *ctx, const char *page_id) {
    for (guint i = 0; i < G_N_ELEMENTS(PAGES); i++) {
        if (g_strcmp0(PAGES[i].id, page_id) == 0 && ctx->page_rows[i]) {
            gtk_list_box_select_row(ctx->sidebar_list, ctx->page_rows[i]);
            break;
        }
    }
}

static void push_theme(AppCtx *ctx, gboolean dark, gboolean dynamic, int hue) {
    ctx->is_dark = dark;
    ctx->dynamic_theme = dynamic;
    ctx->custom_hue = hue;
    apply_state(ctx);

    char hue_buf[16];
    g_snprintf(hue_buf, sizeof(hue_buf), "%d", hue);
    const char *args[] = {
        "setTheme",
        ctx->is_dark ? "true" : "false",
        ctx->dynamic_theme ? "true" : "false",
        hue_buf,
    };
    qs_call(args, 4);
}

static void push_wallpaper(AppCtx *ctx, const char *target, const char *path) {
    set_str(&ctx->wallpaper_target, target);
    if (g_strcmp0(target, "lockscreen") == 0) {
        set_str(&ctx->active_lock_wallpaper, path);
    } else {
        ctx->has_custom_wallpaper = g_strcmp0(path, "auto") != 0;
        if (ctx->has_custom_wallpaper) set_str(&ctx->active_wallpaper, path);
    }
    refresh_wallpapers(ctx);
    const char *args[] = {"setWallpaperTarget", target, path};
    qs_call(args, 3);
}

static void push_dock(AppCtx *ctx) {
    char size_buf[16];
    g_snprintf(size_buf, sizeof(size_buf), "%d", ctx->dock_icon_size);
    const char *args[] = {
        "setDock",
        ctx->dock_align,
        ctx->dock_width_mode,
        ctx->dock_visibility,
        ctx->dock_translucent ? "true" : "false",
        ctx->dock_floating ? "true" : "false",
        ctx->dock_magnify ? "true" : "false",
        size_buf,
    };
    qs_call(args, 8);
}

static void push_behavior(AppCtx *ctx) {
    char anim_buf[16];
    g_snprintf(anim_buf, sizeof(anim_buf), "%.2f", ctx->anim_scale);
    const char *args[] = {
        "setBehavior",
        anim_buf,
        ctx->use_24h ? "true" : "false",
        ctx->desktop_icon_size,
        ctx->desktop_sort,
        ctx->natural_scroll ? "true" : "false",
        ctx->tap_to_click ? "true" : "false",
        ctx->kb_layout,
        ctx->wobbly_windows ? "true" : "false",
    };
    qs_call(args, 9);

    int wf_dur = (ctx->anim_scale <= 1.0)
        ? (int)llround(150.0 + ((ctx->anim_scale - 0.25) / 0.75) * 550.0)
        : (int)llround(700.0 + (ctx->anim_scale - 1.0) * 1300.0);
    if (wf_dur < 80) wf_dur = 80;
    char dur_buf[16];
    g_snprintf(dur_buf, sizeof(dur_buf), "%d", wf_dur);
    set_wayfire_plugin("animate", TRUE);
    set_wayfire_plugin("wobbly", ctx->wobbly_windows);
    update_wayfire_ini("animate", "duration", dur_buf);
    update_wayfire_ini("input", "natural_scroll", ctx->natural_scroll ? "true" : "false");
    update_wayfire_ini("input", "tap_to_click", ctx->tap_to_click ? "true" : "false");
    update_wayfire_ini("input", "xkb_layout", ctx->kb_layout);
    ctx->suppress_ipc_until = g_get_monotonic_time() + 2000000;
}

static void probe_wayfire_ini(AppCtx *ctx) {
    g_autofree char *cfg_path = g_build_filename(g_get_user_config_dir(), "wayfire.ini", NULL);
    g_autofree char *contents = NULL;
    if (!g_file_get_contents(cfg_path, &contents, NULL, NULL)) {
        if (!g_file_get_contents("/etc/xdg/wayfire/wayfire.ini", &contents, NULL, NULL))
            return;
    }
    g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
    char sec[64] = "";
    for (int i = 0; lines[i] != NULL; i++) {
        g_autofree char *t = g_strdup(lines[i]);
        g_strstrip(t);
        if (!t[0] || t[0] == '#') continue;
        if (t[0] == '[') {
            char *end = strchr(t, ']');
            if (end) {
                *end = '\0';
                g_strlcpy(sec, t + 1, sizeof(sec));
            }
            continue;
        }
        char *eq = strchr(t, '=');
        if (!eq) continue;
        *eq = '\0';
        char *k = t;
        char *v = eq + 1;
        g_strstrip(k);
        g_strstrip(v);
        if (g_strcmp0(sec, "core") == 0 && g_strcmp0(k, "plugins") == 0) {
            ctx->wobbly_windows = (strstr(v, "wobbly") != NULL);
        } else if (g_strcmp0(sec, "wobbly") == 0 && g_strcmp0(k, "spring_k") == 0) {
            ctx->wobbly_spring = g_ascii_strtod(v, NULL);
        } else if (g_strcmp0(sec, "wobbly") == 0 && g_strcmp0(k, "friction") == 0) {
            ctx->wobbly_friction = g_ascii_strtod(v, NULL);
        } else if (g_strcmp0(sec, "animate") == 0 && g_strcmp0(k, "minimize_animation") == 0) {
            set_str(&ctx->min_anim, v);
        } else if (g_strcmp0(sec, "animate") == 0 && g_strcmp0(k, "open_animation") == 0) {
            set_str(&ctx->open_anim, v);
        } else if (g_strcmp0(sec, "input") == 0 && g_strcmp0(k, "mouse_cursor_speed") == 0) {
            ctx->cursor_speed = g_ascii_strtod(v, NULL);
        } else if (g_strcmp0(sec, "input") == 0 && g_strcmp0(k, "cursor_size") == 0) {
            ctx->cursor_size = atoi(v);
        }
    }
}

/* --- Sidebar Header Func (no ugly grey rows) --- */
static void sidebar_header_func(GtkListBoxRow *row, GtkListBoxRow *before, gpointer user_data) {
    (void)user_data;
    const char *sec = g_object_get_data(G_OBJECT(row), "page-sec");
    if (!sec) {
        gtk_list_box_row_set_header(row, NULL);
        return;
    }
    const char *prev_sec = before ? g_object_get_data(G_OBJECT(before), "page-sec") : NULL;
    if (before && g_strcmp0(sec, prev_sec) == 0) {
        gtk_list_box_row_set_header(row, NULL);
        return;
    }

    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4);
    if (before) {
        GtkWidget *sep = gtk_separator_new(GTK_ORIENTATION_HORIZONTAL);
        gtk_widget_set_margin_top(sep, 6);
        gtk_widget_set_margin_bottom(sep, 4);
        gtk_box_append(GTK_BOX(box), sep);
    }
    GtkWidget *lbl = gtk_label_new(sec);
    gtk_label_set_xalign(GTK_LABEL(lbl), 0.0f);
    gtk_widget_add_css_class(lbl, "caption-heading");
    gtk_widget_add_css_class(lbl, "dim-label");
    gtk_widget_set_margin_start(lbl, 12);
    gtk_widget_set_margin_top(lbl, 2);
    gtk_widget_set_margin_bottom(lbl, 2);
    gtk_box_append(GTK_BOX(box), lbl);
    gtk_list_box_row_set_header(row, box);
}

/* --- Callbacks --- */
static void on_sidebar_row_selected(GtkListBox *lb, GtkListBoxRow *row, gpointer user_data) {
    (void)lb;
    AppCtx *ctx = user_data;
    if (!row) return;
    const char *page_id = g_object_get_data(G_OBJECT(row), "page-id");
    const char *page_label = g_object_get_data(G_OBJECT(row), "page-label");
    if (!page_id) return;
    adw_window_title_set_title(ctx->content_title, page_label);
    adw_navigation_page_set_title(ctx->content_page, page_label);
    gtk_stack_set_visible_child_name(ctx->stack, page_id);
}

static void on_search_changed(GtkSearchEntry *entry, gpointer user_data) {
    AppCtx *ctx = user_data;
    const char *raw = gtk_editable_get_text(GTK_EDITABLE(entry));
    g_autofree char *q = g_utf8_strdown(raw ? raw : "", -1);
    g_strstrip(q);
    gboolean has_q = q[0] != '\0';

    for (guint i = 0; i < G_N_ELEMENTS(PAGES); i++) {
        GtkWidget *w = GTK_WIDGET(ctx->page_rows[i]);
        if (!has_q) {
            gtk_widget_set_visible(w, TRUE);
            continue;
        }
        const char *lbl = g_object_get_data(G_OBJECT(w), "page-label-lc");
        const char *sec = g_object_get_data(G_OBJECT(w), "page-sec-lc");
        gboolean match = (lbl && strstr(lbl, q) != NULL) || (sec && strstr(sec, q) != NULL);
        gtk_widget_set_visible(w, match);
    }
}

static void on_quick_row_activated(AdwActionRow *row, gpointer user_data) {
    AppCtx *ctx = user_data;
    const char *target = g_object_get_data(G_OBJECT(row), "target-page");
    if (target) navigate_to(ctx, target);
}

static void on_theme_light(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (!ctx->syncing && gtk_toggle_button_get_active(b))
        push_theme(ctx, FALSE, TRUE, ctx->custom_hue);
}

static void on_theme_dark(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (!ctx->syncing && gtk_toggle_button_get_active(b))
        push_theme(ctx, TRUE, TRUE, ctx->custom_hue);
}

static void on_theme_custom(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (!ctx->syncing && gtk_toggle_button_get_active(b))
        push_theme(ctx, ctx->is_dark, FALSE, ctx->custom_hue);
}

static void on_accent_clicked(GtkButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    int hue = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(b), "hue"));
    push_theme(ctx, ctx->is_dark, FALSE, hue);
}

static void on_wobbly_spring_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    double v = gtk_range_get_value(range);
    ctx->wobbly_spring = v;
    char buf[16];
    g_snprintf(buf, sizeof(buf), "%.1f", v);
    gtk_label_set_text(ctx->wobbly_spring_lbl, buf);
    update_wayfire_ini("wobbly", "spring_k", buf);
}

static void on_wobbly_fric_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    double v = gtk_range_get_value(range);
    ctx->wobbly_friction = v;
    char buf[16];
    g_snprintf(buf, sizeof(buf), "%.1f", v);
    gtk_label_set_text(ctx->wobbly_fric_lbl, buf);
    update_wayfire_ini("wobbly", "friction", buf);
}

static void on_min_anim_selected(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    guint idx = adw_combo_row_get_selected(ADW_COMBO_ROW(obj));
    if (idx >= G_N_ELEMENTS(MIN_ANIMS)) return;
    set_wayfire_plugin("animate", TRUE);
    update_wayfire_ini("animate", "minimize_animation", MIN_ANIMS[idx]);
}

static void on_open_anim_selected(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    guint idx = adw_combo_row_get_selected(ADW_COMBO_ROW(obj));
    if (idx >= G_N_ELEMENTS(OPEN_ANIMS)) return;
    set_wayfire_plugin("animate", TRUE);
    update_wayfire_ini("animate", "open_animation", OPEN_ANIMS[idx]);
    update_wayfire_ini("animate", "close_animation", OPEN_ANIMS[idx]);
}

static void on_anim_slider_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    double v = gtk_range_get_value(range);
    ctx->anim_scale = v;
    char buf[24];
    g_snprintf(buf, sizeof(buf), "%.2fx", v);
    gtk_label_set_text(ctx->anim_val_lbl, buf);
    gtk_label_set_text(ctx->q_anim_lbl, buf);
    ctx->syncing = TRUE;
    if (GTK_RANGE(ctx->q_anim_scale) != range) gtk_range_set_value(GTK_RANGE(ctx->q_anim_scale), v);
    if (GTK_RANGE(ctx->anim_slider) != range) gtk_range_set_value(GTK_RANGE(ctx->anim_slider), v);
    ctx->syncing = FALSE;
    push_behavior(ctx);
}

static void on_wifi_toggled(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    gboolean active = adw_switch_row_get_active(ADW_SWITCH_ROW(obj));
    const char *argv[] = {"nmcli", "radio", "wifi", active ? "on" : "off", NULL};
    spawn_argv(argv);
}

static void on_wifi_scan_clicked(GtkButton *b, gpointer user_data) {
    (void)b;
    (void)user_data;
    const char *args[] = {"action", "scanWifi"};
    qs_call(args, 2);
}

static void on_wifi_row_activated(AdwActionRow *row, gpointer user_data) {
    (void)user_data;
    const char *ssid = g_object_get_data(G_OBJECT(row), "ssid");
    if (ssid && ssid[0]) {
        const char *argv[] = {"nmcli", "device", "wifi", "connect", ssid, NULL};
        spawn_argv(argv);
    }
}

static void on_bt_toggled(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    gboolean active = adw_switch_row_get_active(ADW_SWITCH_ROW(obj));
    const char *argv[] = {"bluetoothctl", "power", active ? "on" : "off", NULL};
    spawn_argv(argv);
}

static void on_wp_target(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing || !gtk_toggle_button_get_active(b)) return;
    const char *t = g_object_get_data(G_OBJECT(b), "wp-target");
    set_str(&ctx->wallpaper_target, t);
    refresh_wallpapers(ctx);
}

static void on_wp_add_clicked(GtkButton *b, gpointer user_data) {
    (void)b;
    (void)user_data;
    const char *args[] = {"action", "addWallpaper"};
    qs_call(args, 2);
}

static void on_wp_card_clicked(GtkButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    const char *path = g_object_get_data(G_OBJECT(b), "wp-path");
    push_wallpaper(ctx, ctx->wallpaper_target, path);
}

static void on_dock_vis(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing || !gtk_toggle_button_get_active(b)) return;
    const char *vis = g_object_get_data(G_OBJECT(b), "vis-id");
    set_str(&ctx->dock_visibility, vis);
    push_dock(ctx);
}

static void on_dock_align(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing || !gtk_toggle_button_get_active(b)) return;
    const char *al = g_object_get_data(G_OBJECT(b), "align-id");
    set_str(&ctx->dock_align, al);
    push_dock(ctx);
}

static void on_dock_sw(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)obj;
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    ctx->dock_floating = !adw_switch_row_get_active(ctx->dock_merged_sw);
    ctx->dock_translucent = adw_switch_row_get_active(ctx->dock_glass_sw);
    ctx->dock_magnify = adw_switch_row_get_active(ctx->dock_mag_sw);
    push_dock(ctx);
}

static void on_dock_size_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    int sz = (int)llround(gtk_range_get_value(range));
    ctx->dock_icon_size = sz;
    char sub[24];
    g_snprintf(sub, sizeof(sub), "%d px", sz);
    adw_action_row_set_subtitle(ctx->dock_size_row, sub);
    push_dock(ctx);
}

static void on_vol_slider_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    int pct = (int)llround(gtk_range_get_value(range));
    char lbl[16];
    g_snprintf(lbl, sizeof(lbl), "%d%%", pct);
    gtk_label_set_text(ctx->vol_lbl, lbl);
    char arg[16];
    g_snprintf(arg, sizeof(arg), "%.2f", (double)pct / 100.0);
    const char *argv[] = {"wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", arg, NULL};
    spawn_argv(argv);
}

static void on_mute_toggled(GtkToggleButton *b, gpointer user_data) {
    (void)user_data;
    const char *argv[] = {"wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", gtk_toggle_button_get_active(b) ? "1" : "0", NULL};
    spawn_argv(argv);
}

static void on_bright_slider_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    int pct = (int)llround(gtk_range_get_value(range));
    ctx->brightness_pct = pct;
    char buf[16];
    g_snprintf(buf, sizeof(buf), "%d%%", pct);
    gtk_label_set_text(ctx->bright_lbl, buf);
    const char *argv[] = {"brightnessctl", "set", buf, NULL};
    spawn_argv(argv);
}

static void on_display_apply_clicked(GtkButton *b, gpointer user_data) {
    (void)b;
    AppCtx *ctx = user_data;
    if (!ctx->display_output || !ctx->display_output[0]) return;
    guint mode_idx = adw_combo_row_get_selected(ctx->disp_res_row);
    guint scale_idx = adw_combo_row_get_selected(ctx->disp_scale_row);
    const char *mode = (mode_idx < ctx->display_modes->len)
                           ? g_ptr_array_index(ctx->display_modes, mode_idx)
                           : NULL;
    char scale_buf[16];
    double sc = (scale_idx < G_N_ELEMENTS(SCALE_VALS)) ? SCALE_VALS[scale_idx] : 1.0;
    g_snprintf(scale_buf, sizeof(scale_buf), "%.2f", sc);

    if (mode && mode[0]) {
        const char *argv[] = {"wlr-randr", "--output", ctx->display_output, "--mode", mode, "--scale", scale_buf, NULL};
        spawn_argv(argv);
    } else {
        const char *argv[] = {"wlr-randr", "--output", ctx->display_output, "--scale", scale_buf, NULL};
        spawn_argv(argv);
    }
}

static void on_cursor_speed_changed(GtkRange *range, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    double sp = gtk_range_get_value(range);
    ctx->cursor_speed = sp;
    char buf[16];
    g_snprintf(buf, sizeof(buf), "%+.1f", sp);
    gtk_label_set_text(ctx->cursor_speed_lbl, buf);
    char wf_buf[16];
    g_snprintf(wf_buf, sizeof(wf_buf), "%.2f", sp);
    update_wayfire_ini("input", "mouse_cursor_speed", wf_buf);
    update_wayfire_ini("input", "touchpad_cursor_speed", wf_buf);
}

static void on_cursor_size_selected(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    guint idx = adw_combo_row_get_selected(ADW_COMBO_ROW(obj));
    if (idx >= G_N_ELEMENTS(CURSOR_SIZES)) return;
    ctx->cursor_size = CURSOR_SIZES[idx];
    char buf[16];
    g_snprintf(buf, sizeof(buf), "%d", ctx->cursor_size);
    const char *gs_argv[] = {"gsettings", "set", "org.gnome.desktop.interface", "cursor-size", buf, NULL};
    spawn_argv(gs_argv);
    update_wayfire_ini("input", "cursor_size", buf);
}

static void on_kb_layout_selected(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    guint idx = adw_combo_row_get_selected(ADW_COMBO_ROW(obj));
    if (idx >= G_N_ELEMENTS(KB_LAYOUTS)) return;
    set_str(&ctx->kb_layout, KB_LAYOUTS[idx]);
    push_behavior(ctx);
}

static void on_behavior_sw(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)obj;
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    ctx->natural_scroll = adw_switch_row_get_active(ctx->nat_scroll_sw);
    ctx->tap_to_click = adw_switch_row_get_active(ctx->tap_click_sw);
    ctx->use_24h = adw_switch_row_get_active(ctx->clock_24_sw);
    ctx->wobbly_windows = adw_switch_row_get_active(ctx->wobbly_sw);
    push_behavior(ctx);
}

static void on_lock_now(GtkButton *b, gpointer user_data) {
    (void)b;
    (void)user_data;
    const char *args[] = {"action", "lock"};
    qs_call(args, 2);
}

static void on_power_row_activated(AdwActionRow *row, gpointer user_data) {
    (void)user_data;
    const char *action = g_object_get_data(G_OBJECT(row), "power-action");
    const char *args[] = {"action", action};
    qs_call(args, 2);
}

static void on_copy_details_clicked(GtkButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    g_autofree char *txt = g_strdup_printf(
        "OS: Arcade Linux (Arcade Candy Desktop)\n"
        "Kernel: %s\n"
        "Graphics Platform: Wayland (Wayfire)\n"
        "Processor: %s\n"
        "Memory: %s\n"
        "Hardware: %s %s\n",
        ctx->system_kernel, ctx->system_cpu, ctx->mem_total_str,
        ctx->dmi_vendor, ctx->dmi_product);
    GdkClipboard *cb = gtk_widget_get_clipboard(GTK_WIDGET(b));
    gdk_clipboard_set_text(cb, txt);
}

/* --- Display Resolution Probing (wlr-randr --json + GDK fallback) --- */
static void on_wlr_randr_finished(GObject *src, GAsyncResult *res, gpointer user_data) {
    AppCtx *ctx = user_data;
    g_autofree char *out = NULL;
    if (!g_subprocess_communicate_utf8_finish(G_SUBPROCESS(src), res, &out, NULL, NULL) || !out || !out[0])
        return;

    g_autoptr(JsonParser) parser = json_parser_new();
    if (!json_parser_load_from_data(parser, out, -1, NULL)) return;
    JsonNode *root = json_parser_get_root(parser);
    if (!root || !JSON_NODE_HOLDS_ARRAY(root)) return;
    JsonArray *outputs = json_node_get_array(root);
    if (json_array_get_length(outputs) == 0) return;

    JsonObject *first = json_array_get_object_element(outputs, 0);
    const char *name = json_object_get_string_member(first, "name");
    set_str(&ctx->display_output, name);
    adw_action_row_set_subtitle(ctx->disp_out_row, name ? name : "Unknown");

    g_ptr_array_set_size(ctx->display_modes, 0);
    g_autoptr(GtkStringList) sl = gtk_string_list_new(NULL);
    guint sel_idx = 0;

    if (json_object_has_member(first, "modes")) {
        JsonArray *modes = json_object_get_array_member(first, "modes");
        for (guint i = 0; i < json_array_get_length(modes); i++) {
            JsonObject *m = json_array_get_object_element(modes, i);
            int w = (int)json_object_get_int_member(m, "width");
            int h = (int)json_object_get_int_member(m, "height");
            double r = json_object_get_double_member(m, "refresh");
            gboolean cur = json_object_has_member(m, "current") && json_object_get_boolean_member(m, "current");
            char *mode_str = g_strdup_printf("%dx%d@%.2fHz", w, h, r);
            g_ptr_array_add(ctx->display_modes, mode_str);
            gtk_string_list_append(sl, mode_str);
            if (cur) sel_idx = i;
        }
    }
    ctx->syncing = TRUE;
    adw_combo_row_set_model(ctx->disp_res_row, G_LIST_MODEL(sl));
    adw_combo_row_set_selected(ctx->disp_res_row, sel_idx);
    ctx->syncing = FALSE;
}

static void probe_displays(AppCtx *ctx) {
    /* Populate GDK fallback immediately */
    GListModel *monitors = gdk_display_get_monitors(gdk_display_get_default());
    if (monitors && g_list_model_get_n_items(monitors) > 0) {
        g_autoptr(GdkMonitor) mon = g_list_model_get_item(monitors, 0);
        GdkRectangle geom;
        gdk_monitor_get_geometry(mon, &geom);
        const char *conn = gdk_monitor_get_connector(mon);
        if (conn) {
            set_str(&ctx->display_output, conn);
            adw_action_row_set_subtitle(ctx->disp_out_row, conn);
        }
        g_autofree char *fallback_mode = g_strdup_printf("%dx%d", geom.width, geom.height);
        g_ptr_array_set_size(ctx->display_modes, 0);
        g_ptr_array_add(ctx->display_modes, g_strdup(fallback_mode));
        g_autoptr(GtkStringList) sl = gtk_string_list_new((const char *const[]){fallback_mode, NULL});
        adw_combo_row_set_model(ctx->disp_res_row, G_LIST_MODEL(sl));
    }

    const char *argv[] = {"wlr-randr", "--json", NULL};
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_STDOUT_PIPE | G_SUBPROCESS_FLAGS_STDERR_SILENCE, NULL);
    if (proc) {
        g_subprocess_communicate_utf8_async(proc, NULL, NULL, on_wlr_randr_finished, ctx);
    }
}

/* --- Dynamic Lists --- */
static void refresh_wifi_networks(AppCtx *ctx) {
    GString *sig = g_string_new("");
    for (guint i = 0; i < ctx->wifi_ssids->len; i++) {
        const char *ssid = g_ptr_array_index(ctx->wifi_ssids, i);
        gboolean act = g_array_index(ctx->wifi_active, gboolean, i);
        g_string_append_printf(sig, "%s:%d|", ssid, act ? 1 : 0);
    }
    if (g_strcmp0(sig->str, ctx->wifi_sig) == 0) {
        g_string_free(sig, TRUE);
        return;
    }
    g_free(ctx->wifi_sig);
    ctx->wifi_sig = g_string_free(sig, FALSE);

    for (guint i = 0; i < ctx->wifi_net_rows->len; i++) {
        adw_preferences_group_remove(ctx->wifi_net_group, g_ptr_array_index(ctx->wifi_net_rows, i));
    }
    g_ptr_array_set_size(ctx->wifi_net_rows, 0);

    for (guint i = 0; i < ctx->wifi_ssids->len; i++) {
        const char *ssid = g_ptr_array_index(ctx->wifi_ssids, i);
        gboolean act = g_array_index(ctx->wifi_active, gboolean, i);
        AdwActionRow *row = ADW_ACTION_ROW(adw_action_row_new());
        adw_preferences_row_set_title(ADW_PREFERENCES_ROW(row), ssid);
        if (act) adw_action_row_set_subtitle(row, "Connected");
        gtk_list_box_row_set_activatable(GTK_LIST_BOX_ROW(row), TRUE);
        adw_action_row_add_prefix(row, arcade_system_icon("wifi", 16));
        g_object_set_data_full(G_OBJECT(row), "ssid", g_strdup(ssid), g_free);
        g_signal_connect(row, "activated", G_CALLBACK(on_wifi_row_activated), ctx);
        adw_preferences_group_add(ctx->wifi_net_group, GTK_WIDGET(row));
        g_ptr_array_add(ctx->wifi_net_rows, row);
    }
}

static void refresh_wallpapers(AppCtx *ctx) {
    gboolean is_lock = g_strcmp0(ctx->wallpaper_target, "lockscreen") == 0;
    GString *sig = g_string_new(ctx->wallpaper_target);
    g_string_append_printf(sig, "|%s|%s|",
                           ctx->has_custom_wallpaper ? ctx->active_wallpaper : "",
                           ctx->active_lock_wallpaper);
    for (guint i = 0; i < ctx->wallpapers->len; i++) {
        g_string_append(sig, g_ptr_array_index(ctx->wallpapers, i));
        g_string_append_c(sig, '|');
    }
    if (g_strcmp0(sig->str, ctx->wallpapers_sig) == 0) {
        g_string_free(sig, TRUE);
        return;
    }
    g_free(ctx->wallpapers_sig);
    ctx->wallpapers_sig = g_string_free(sig, FALSE);

    GtkWidget *child;
    while ((child = gtk_widget_get_first_child(GTK_WIDGET(ctx->wp_flow))) != NULL) {
        gtk_flow_box_remove(ctx->wp_flow, child);
    }

    gboolean def_active = is_lock ? (g_strcmp0(ctx->active_lock_wallpaper, "unsplash") == 0)
                                  : !ctx->has_custom_wallpaper;
    GtkWidget *def_btn = gtk_button_new_with_label(is_lock ? "Unsplash Default" : "Theme Auto");
    gtk_widget_set_size_request(def_btn, 150, 90);
    gtk_widget_add_css_class(def_btn, "wallpaper-card");
    if (def_active) gtk_widget_add_css_class(def_btn, "selected");
    g_object_set_data_full(G_OBJECT(def_btn), "wp-path",
                           g_strdup(is_lock ? "unsplash" : "auto"), g_free);
    g_signal_connect(def_btn, "clicked", G_CALLBACK(on_wp_card_clicked), ctx);
    gtk_flow_box_append(ctx->wp_flow, def_btn);

    for (guint i = 0; i < ctx->wallpapers->len; i++) {
        const char *path = g_ptr_array_index(ctx->wallpapers, i);
        if (!path || !path[0]) continue;
        gboolean is_sel = is_lock ? (g_strcmp0(path, ctx->active_lock_wallpaper) == 0)
                                  : (ctx->has_custom_wallpaper && g_strcmp0(path, ctx->active_wallpaper) == 0);
        GtkWidget *pic = gtk_picture_new_for_filename(path);
        gtk_picture_set_content_fit(GTK_PICTURE(pic), GTK_CONTENT_FIT_COVER);
        gtk_widget_set_size_request(pic, 150, 90);

        GtkWidget *btn = gtk_button_new();
        gtk_button_set_child(GTK_BUTTON(btn), pic);
        gtk_widget_add_css_class(btn, "wallpaper-card");
        if (is_sel) gtk_widget_add_css_class(btn, "selected");
        g_object_set_data_full(G_OBJECT(btn), "wp-path", g_strdup(path), g_free);
        g_signal_connect(btn, "clicked", G_CALLBACK(on_wp_card_clicked), ctx);
        gtk_flow_box_append(ctx->wp_flow, btn);
    }
}

static void apply_state(AppCtx *ctx) {
    ctx->syncing = TRUE;

    AdwStyleManager *sm = adw_style_manager_get_default();
    adw_style_manager_set_color_scheme(
        sm, ctx->is_dark ? ADW_COLOR_SCHEME_FORCE_DARK : ADW_COLOR_SCHEME_FORCE_LIGHT);

    if (ctx->dynamic_theme) {
        gtk_toggle_button_set_active(ctx->is_dark ? ctx->btn_dark : ctx->btn_light, TRUE);
        gtk_toggle_button_set_active(ctx->is_dark ? ctx->q_btn_dark : ctx->q_btn_light, TRUE);
    } else {
        gtk_toggle_button_set_active(ctx->btn_custom, TRUE);
        gtk_toggle_button_set_active(ctx->q_btn_custom, TRUE);
    }

    for (guint i = 0; i < G_N_ELEMENTS(ACCENTS); i++) {
        if (!ctx->dynamic_theme && abs(ctx->custom_hue - ACCENTS[i].hue) < 10)
            gtk_widget_add_css_class(GTK_WIDGET(ctx->accent_btns[i]), "selected");
        else
            gtk_widget_remove_css_class(GTK_WIDGET(ctx->accent_btns[i]), "selected");
    }

    char anim_buf[16];
    g_snprintf(anim_buf, sizeof(anim_buf), "%.2fx", ctx->anim_scale);
    gtk_range_set_value(GTK_RANGE(ctx->q_anim_scale), ctx->anim_scale);
    gtk_range_set_value(GTK_RANGE(ctx->anim_slider), ctx->anim_scale);
    gtk_label_set_text(ctx->q_anim_lbl, anim_buf);
    gtk_label_set_text(ctx->anim_val_lbl, anim_buf);
    adw_switch_row_set_active(ctx->wobbly_sw, ctx->wobbly_windows);

    char spr_buf[16], fric_buf[16], spd_buf[16];
    g_snprintf(spr_buf, sizeof(spr_buf), "%.1f", ctx->wobbly_spring);
    g_snprintf(fric_buf, sizeof(fric_buf), "%.1f", ctx->wobbly_friction);
    g_snprintf(spd_buf, sizeof(spd_buf), "%+.1f", ctx->cursor_speed);
    gtk_range_set_value(GTK_RANGE(ctx->wobbly_spring_slider), ctx->wobbly_spring);
    gtk_label_set_text(ctx->wobbly_spring_lbl, spr_buf);
    gtk_range_set_value(GTK_RANGE(ctx->wobbly_fric_slider), ctx->wobbly_friction);
    gtk_label_set_text(ctx->wobbly_fric_lbl, fric_buf);
    gtk_range_set_value(GTK_RANGE(ctx->cursor_speed_slider), ctx->cursor_speed);
    gtk_label_set_text(ctx->cursor_speed_lbl, spd_buf);

    for (guint i = 0; i < G_N_ELEMENTS(MIN_ANIMS); i++) {
        if (g_strcmp0(ctx->min_anim, MIN_ANIMS[i]) == 0) {
            adw_combo_row_set_selected(ctx->min_anim_row, i);
            break;
        }
    }
    for (guint i = 0; i < G_N_ELEMENTS(OPEN_ANIMS); i++) {
        if (g_strcmp0(ctx->open_anim, OPEN_ANIMS[i]) == 0) {
            adw_combo_row_set_selected(ctx->open_anim_row, i);
            break;
        }
    }
    for (guint i = 0; i < G_N_ELEMENTS(CURSOR_SIZES); i++) {
        if (ctx->cursor_size == CURSOR_SIZES[i]) {
            adw_combo_row_set_selected(ctx->cursor_size_row, i);
            break;
        }
    }

    adw_switch_row_set_active(ctx->wifi_sw, ctx->wifi_enabled);
    adw_switch_row_set_active(ctx->bt_sw, ctx->bt_powered);

    for (guint i = 0; i < G_N_ELEMENTS(VIS_OPTIONS); i++) {
        if (g_strcmp0(ctx->dock_visibility, VIS_OPTIONS[i].id) == 0)
            gtk_toggle_button_set_active(ctx->vis_btns[i], TRUE);
    }
    const char *aligns[] = {"left", "center", "right"};
    for (guint i = 0; i < 3; i++) {
        if (g_strcmp0(ctx->dock_align, aligns[i]) == 0)
            gtk_toggle_button_set_active(ctx->align_btns[i], TRUE);
    }
    adw_switch_row_set_active(ctx->dock_merged_sw, !ctx->dock_floating);
    adw_switch_row_set_active(ctx->dock_glass_sw, ctx->dock_translucent);
    adw_switch_row_set_active(ctx->dock_mag_sw, ctx->dock_magnify);
    gtk_range_set_value(GTK_RANGE(ctx->dock_size_slider), ctx->dock_icon_size);
    char size_sub[24];
    g_snprintf(size_sub, sizeof(size_sub), "%d px", ctx->dock_icon_size);
    adw_action_row_set_subtitle(ctx->dock_size_row, size_sub);

    gtk_range_set_value(GTK_RANGE(ctx->bright_slider), ctx->brightness_pct);
    char bbuf[16];
    g_snprintf(bbuf, sizeof(bbuf), "%d%%", ctx->brightness_pct);
    gtk_label_set_text(ctx->bright_lbl, bbuf);

    adw_switch_row_set_active(ctx->nat_scroll_sw, ctx->natural_scroll);
    adw_switch_row_set_active(ctx->tap_click_sw, ctx->tap_to_click);
    for (guint i = 0; i < G_N_ELEMENTS(KB_LAYOUTS); i++) {
        if (g_strcmp0(ctx->kb_layout, KB_LAYOUTS[i]) == 0) {
            adw_combo_row_set_selected(ctx->kb_layout_row, i);
            break;
        }
    }
    adw_switch_row_set_active(ctx->clock_24_sw, ctx->use_24h);

    adw_action_row_set_subtitle(
        ctx->lock_row,
        g_strcmp0(ctx->active_lock_wallpaper, "unsplash") == 0 ? "Unsplash Default" : "Custom");

    adw_action_row_set_subtitle(ctx->about_user_row, ctx->current_user);
    adw_action_row_set_subtitle(ctx->about_kernel_row, ctx->system_kernel);
    adw_action_row_set_subtitle(ctx->about_cpu_row, ctx->system_cpu);
    adw_action_row_set_subtitle(ctx->about_mem_row, ctx->mem_total_str);
    adw_action_row_set_subtitle(ctx->about_gpu_row, ctx->gpu_name);
    g_autofree char *hw_str = g_strdup_printf("%s — %s", ctx->dmi_vendor, ctx->dmi_product);
    adw_action_row_set_subtitle(ctx->about_hw_row, hw_str);
    g_autofree char *load_str = g_strdup_printf("CPU %s  ·  RAM %s", ctx->cpu_text, ctx->ram_text);
    adw_action_row_set_subtitle(ctx->about_load_row, load_str);

    gboolean is_lock_target = g_strcmp0(ctx->wallpaper_target, "lockscreen") == 0;
    gtk_toggle_button_set_active(is_lock_target ? ctx->wp_btn_lock : ctx->wp_btn_desktop, TRUE);

    refresh_wallpapers(ctx);
    refresh_wifi_networks(ctx);

    ctx->syncing = FALSE;
}

/* --- Async IPC State Polling --- */
static const char *json_str(JsonObject *obj, const char *key, const char *def) {
    if (!json_object_has_member(obj, key)) return def;
    JsonNode *n = json_object_get_member(obj, key);
    if (!JSON_NODE_HOLDS_VALUE(n)) return def;
    const char *s = json_node_get_string(n);
    return s ? s : def;
}

static gboolean json_bool(JsonObject *obj, const char *key, gboolean def) {
    if (!json_object_has_member(obj, key)) return def;
    JsonNode *n = json_object_get_member(obj, key);
    return JSON_NODE_HOLDS_VALUE(n) ? json_node_get_boolean(n) : def;
}

static int json_int(JsonObject *obj, const char *key, int def) {
    if (!json_object_has_member(obj, key)) return def;
    JsonNode *n = json_object_get_member(obj, key);
    return JSON_NODE_HOLDS_VALUE(n) ? (int)json_node_get_int(n) : def;
}

static double json_dbl(JsonObject *obj, const char *key, double def) {
    if (!json_object_has_member(obj, key)) return def;
    JsonNode *n = json_object_get_member(obj, key);
    return JSON_NODE_HOLDS_VALUE(n) ? json_node_get_double(n) : def;
}

static void on_ipc_finished(GObject *src, GAsyncResult *res, gpointer user_data) {
    AppCtx *ctx = user_data;
    ctx->poll_in_flight = FALSE;

    g_autofree char *stdout_buf = NULL;
    g_autoptr(GError) err = NULL;
    if (!g_subprocess_communicate_utf8_finish(G_SUBPROCESS(src), res, &stdout_buf, NULL, &err))
        return;
    if (!stdout_buf || !stdout_buf[0]) return;

    g_autoptr(JsonParser) parser = json_parser_new();
    if (!json_parser_load_from_data(parser, stdout_buf, -1, NULL)) return;
    JsonNode *root = json_parser_get_root(parser);
    if (!root || !JSON_NODE_HOLDS_OBJECT(root)) return;

    JsonObject *o = json_node_get_object(root);
    ctx->is_dark = json_bool(o, "isDarkTheme", ctx->is_dark);
    ctx->dynamic_theme = json_bool(o, "dynamicTheme", ctx->dynamic_theme);
    ctx->custom_hue = json_int(o, "customHue", ctx->custom_hue);
    set_str(&ctx->active_wallpaper, json_str(o, "activeWallpaper", ""));
    ctx->has_custom_wallpaper = json_bool(o, "hasCustomWallpaper", FALSE);
    set_str(&ctx->active_lock_wallpaper, json_str(o, "activeLockWallpaper", "unsplash"));
    set_str(&ctx->wallpaper_target, json_str(o, "wallpaperTarget", "desktop"));
    set_str(&ctx->dock_align, json_str(o, "dockAlign", "center"));
    set_str(&ctx->dock_width_mode, json_str(o, "dockWidthMode", "fit"));
    set_str(&ctx->dock_visibility, json_str(o, "dockVisibility", "dodge"));
    ctx->dock_translucent = json_bool(o, "dockTranslucent", TRUE);
    ctx->dock_floating = json_bool(o, "dockFloating", FALSE);
    ctx->dock_magnify = json_bool(o, "dockMagnify", TRUE);
    ctx->dock_icon_size = json_int(o, "dockIconSize", 48);
    if (g_get_monotonic_time() >= ctx->suppress_ipc_until) {
        ctx->anim_scale = json_dbl(o, "animScale", 1.0);
        ctx->use_24h = json_bool(o, "use24HourClock", FALSE);
        set_str(&ctx->desktop_icon_size, json_str(o, "desktopIconSizeMode", "medium"));
        set_str(&ctx->desktop_sort, json_str(o, "desktopSortMode", "name"));
        ctx->natural_scroll = json_bool(o, "naturalScroll", TRUE);
        ctx->tap_to_click = json_bool(o, "tapToClick", TRUE);
        set_str(&ctx->kb_layout, json_str(o, "kbLayout", "us"));
        ctx->wobbly_windows = json_bool(o, "wobblyWindows", ctx->wobbly_windows);
    }
    set_str(&ctx->current_user, json_str(o, "currentUser", ctx->current_user));
    set_str(&ctx->cpu_text, json_str(o, "cpuText", "0%"));
    set_str(&ctx->ram_text, json_str(o, "ramText", "0%"));
    ctx->brightness_pct = json_int(o, "brightnessPct", 100);
    ctx->wifi_enabled = json_bool(o, "wifiEnabled", TRUE);
    ctx->bt_powered = json_bool(o, "btPowered", FALSE);
    set_str(&ctx->system_kernel, json_str(o, "systemKernel", "Linux"));
    set_str(&ctx->system_cpu, json_str(o, "systemCpuModel", "x86_64"));

    g_ptr_array_set_size(ctx->wallpapers, 0);
    if (json_object_has_member(o, "wallpapers")) {
        JsonNode *wn = json_object_get_member(o, "wallpapers");
        if (JSON_NODE_HOLDS_ARRAY(wn)) {
            JsonArray *arr = json_node_get_array(wn);
            for (guint i = 0; i < json_array_get_length(arr); i++) {
                JsonObject *wo = json_array_get_object_element(arr, i);
                if (wo) g_ptr_array_add(ctx->wallpapers, g_strdup(json_str(wo, "path", "")));
            }
        }
    }

    g_ptr_array_set_size(ctx->wifi_ssids, 0);
    g_array_set_size(ctx->wifi_active, 0);
    if (json_object_has_member(o, "wifiNetworks")) {
        JsonNode *nn = json_object_get_member(o, "wifiNetworks");
        if (JSON_NODE_HOLDS_ARRAY(nn)) {
            JsonArray *arr = json_node_get_array(nn);
            for (guint i = 0; i < json_array_get_length(arr); i++) {
                JsonObject *no = json_array_get_object_element(arr, i);
                if (no) {
                    g_ptr_array_add(ctx->wifi_ssids, g_strdup(json_str(no, "ssid", "")));
                    gboolean act = json_bool(no, "active", FALSE);
                    g_array_append_val(ctx->wifi_active, act);
                }
            }
        }
    }

    apply_state(ctx);
}

static void fetch_state_async(AppCtx *ctx) {
    if (ctx->poll_in_flight) return;
    ctx->poll_in_flight = TRUE;
    const char *argv[] = {"qs", "ipc", "-p", IPC_TARGET, "call", "arcade-settings", "getState", NULL};
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_STDOUT_PIPE | G_SUBPROCESS_FLAGS_STDERR_SILENCE, NULL);
    if (!proc) {
        ctx->poll_in_flight = FALSE;
        return;
    }
    g_subprocess_communicate_utf8_async(proc, NULL, NULL, on_ipc_finished, ctx);
}

static gboolean on_poll_timer(gpointer user_data) {
    AppCtx *ctx = user_data;
    if (gtk_widget_get_visible(GTK_WIDGET(ctx->win))) fetch_state_async(ctx);
    return G_SOURCE_CONTINUE;
}

/* --- Helper for slider + value label --- */
static GtkScale *make_slider(double min, double max, double step, double val,
                             GtkLabel **out_lbl, const char *init_txt, GtkWidget **out_box) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_valign(box, GTK_ALIGN_CENTER);
    GtkScale *sc = GTK_SCALE(gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, min, max, step));
    gtk_widget_set_size_request(GTK_WIDGET(sc), 180, -1);
    gtk_range_set_value(GTK_RANGE(sc), val);
    gtk_scale_set_draw_value(sc, FALSE);
    GtkLabel *lbl = GTK_LABEL(gtk_label_new(init_txt));
    gtk_widget_set_size_request(GTK_WIDGET(lbl), 46, -1);
    gtk_label_set_xalign(lbl, 1.0f);
    gtk_widget_add_css_class(GTK_WIDGET(lbl), "dim-label");
    gtk_box_append(GTK_BOX(box), GTK_WIDGET(sc));
    gtk_box_append(GTK_BOX(box), GTK_WIDGET(lbl));
    *out_lbl = lbl;
    *out_box = box;
    return sc;
}

/* --- Users & Profile Picture Helpers --- */
static gboolean is_user_in_wheel(const char *username) {
    if (!username || !username[0]) return FALSE;
    g_autofree char *grp = NULL;
    if (!g_file_get_contents("/etc/group", &grp, NULL, NULL)) return FALSE;
    g_auto(GStrv) lines = g_strsplit(grp, "\n", -1);
    for (int i = 0; lines[i]; i++) {
        if (g_str_has_prefix(lines[i], "wheel:")) {
            g_auto(GStrv) fields = g_strsplit(lines[i], ":", 4);
            if (fields[0] && fields[1] && fields[2] && fields[3]) {
                g_auto(GStrv) members = g_strsplit(fields[3], ",", -1);
                for (int j = 0; members[j]; j++) {
                    if (g_strcmp0(g_strstrip(members[j]), username) == 0) return TRUE;
                }
            }
            break;
        }
    }
    return FALSE;
}

static char *find_avatar_for_user(const char *username) {
    if (!username || !username[0]) return NULL;
    g_autofree char *acct = g_strdup_printf("/var/lib/AccountsService/icons/%s", username);
    if (g_file_test(acct, G_FILE_TEST_IS_REGULAR)) return g_steal_pointer(&acct);
    if (g_strcmp0(username, g_get_user_name()) == 0) {
        const char *home = g_get_home_dir();
        g_autofree char *face = g_build_filename(home, ".face", NULL);
        if (g_file_test(face, G_FILE_TEST_IS_REGULAR)) return g_steal_pointer(&face);
        g_autofree char *face_icon = g_build_filename(home, ".face.icon", NULL);
        if (g_file_test(face_icon, G_FILE_TEST_IS_REGULAR)) return g_steal_pointer(&face_icon);
    } else {
        g_autofree char *home_face = g_strdup_printf("/home/%s/.face", username);
        if (g_file_test(home_face, G_FILE_TEST_IS_REGULAR)) return g_steal_pointer(&home_face);
    }
    return NULL;
}

static void apply_avatar_to_widget(AdwAvatar *avatar, const char *username) {
    if (!avatar) return;
    adw_avatar_set_text(avatar, username ? username : "User");
    g_autofree char *path = find_avatar_for_user(username);
    if (path) {
        g_autoptr(GdkTexture) tex = gdk_texture_new_from_filename(path, NULL);
        adw_avatar_set_custom_image(avatar, tex ? GDK_PAINTABLE(tex) : NULL);
    } else {
        adw_avatar_set_custom_image(avatar, NULL);
    }
}

static void refresh_users_list(AppCtx *ctx);

static void refresh_current_avatar(AppCtx *ctx) {
    if (!ctx->user_avatar || !ctx->user_profile_row) return;
    apply_avatar_to_widget(ctx->user_avatar, ctx->current_user);
    gboolean is_admin = is_user_in_wheel(ctx->current_user);
    adw_action_row_set_subtitle(ctx->user_profile_row, is_admin ? "Administrator (sudo)" : "Standard User");
}

static void on_avatar_dialog_done(GObject *src, GAsyncResult *res, gpointer user_data) {
    AppCtx *ctx = user_data;
    g_autoptr(GError) err = NULL;
    g_autoptr(GFile) file = gtk_file_dialog_open_finish(GTK_FILE_DIALOG(src), res, &err);
    if (!file) return;

    g_autofree char *src_path = g_file_get_path(file);
    if (!src_path) return;

    const char *home = g_get_home_dir();
    g_autofree char *face_path = g_build_filename(home, ".face", NULL);
    g_autoptr(GFile) dst_face = g_file_new_for_path(face_path);
    g_file_copy(file, dst_face, G_FILE_COPY_OVERWRITE, NULL, NULL, NULL, NULL);
    chmod(face_path, 0644);

    /* Also install into AccountsService icons so greeter & lockscreen can read it */
    g_autofree char *acct_path = g_strdup_printf("/var/lib/AccountsService/icons/%s", ctx->current_user);
    g_autoptr(GFile) dst_acct = g_file_new_for_path(acct_path);
    if (!g_file_copy(file, dst_acct, G_FILE_COPY_OVERWRITE, NULL, NULL, NULL, NULL)) {
        const char *argv[] = {"pkexec", "install", "-Dm644", src_path, acct_path, NULL};
        g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_NONE, NULL);
        if (proc) g_subprocess_wait(proc, NULL, NULL);
    } else {
        chmod(acct_path, 0644);
    }

    refresh_current_avatar(ctx);
    refresh_users_list(ctx);
}

static void on_choose_avatar_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    AppCtx *ctx = user_data;
    g_autoptr(GtkFileDialog) dlg = gtk_file_dialog_new();
    gtk_file_dialog_set_title(dlg, "Choose Profile Picture");
    g_autoptr(GtkFileFilter) filter = gtk_file_filter_new();
    gtk_file_filter_set_name(filter, "Images");
    gtk_file_filter_add_mime_type(filter, "image/png");
    gtk_file_filter_add_mime_type(filter, "image/jpeg");
    gtk_file_filter_add_mime_type(filter, "image/webp");
    g_autoptr(GListStore) filters = g_list_store_new(GTK_TYPE_FILE_FILTER);
    g_list_store_append(filters, filter);
    gtk_file_dialog_set_filters(dlg, G_LIST_MODEL(filters));
    gtk_file_dialog_open(dlg, GTK_WINDOW(ctx->win), NULL, on_avatar_dialog_done, ctx);
}

static void on_remove_avatar_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    AppCtx *ctx = user_data;
    const char *home = g_get_home_dir();
    g_autofree char *face_path = g_build_filename(home, ".face", NULL);
    g_autofree char *face_icon = g_build_filename(home, ".face.icon", NULL);
    unlink(face_path);
    unlink(face_icon);
    g_autofree char *acct_path = g_strdup_printf("/var/lib/AccountsService/icons/%s", ctx->current_user);
    if (g_file_test(acct_path, G_FILE_TEST_EXISTS)) {
        if (unlink(acct_path) != 0) {
            const char *argv[] = {"pkexec", "rm", "-f", acct_path, NULL};
            g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_NONE, NULL);
            if (proc) g_subprocess_wait(proc, NULL, NULL);
        }
    }
    refresh_current_avatar(ctx);
    refresh_users_list(ctx);
}

static void on_user_admin_toggled(GtkSwitch *sw, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    const char *uname = g_object_get_data(G_OBJECT(sw), "target-user");
    if (!uname) return;
    gboolean want_admin = gtk_switch_get_active(sw);
    const char *argv_add[] = {"pkexec", "usermod", "-aG", "wheel", uname, NULL};
    const char *argv_del[] = {"pkexec", "gpasswd", "-d", uname, "wheel", NULL};
    g_autoptr(GSubprocess) proc = g_subprocess_newv(want_admin ? argv_add : argv_del, G_SUBPROCESS_FLAGS_NONE, NULL);
    if (proc) g_subprocess_wait(proc, NULL, NULL);
    refresh_current_avatar(ctx);
    refresh_users_list(ctx);
}

static void on_user_delete_clicked(GtkButton *btn, gpointer user_data) {
    AppCtx *ctx = user_data;
    const char *uname = g_object_get_data(G_OBJECT(btn), "target-user");
    if (!uname || g_strcmp0(uname, ctx->current_user) == 0) return;
    g_autofree char *acct = g_strdup_printf("/var/lib/AccountsService/icons/%s", uname);
    const char *argv[] = {"pkexec", "sh", "-c", "userdel -r \"$1\" && rm -f \"$2\"", "_", uname, acct, NULL};
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_NONE, NULL);
    if (proc) g_subprocess_wait(proc, NULL, NULL);
    refresh_users_list(ctx);
}

static void refresh_users_list(AppCtx *ctx) {
    if (!ctx->users_list_group || !ctx->user_rows) return;
    ctx->syncing = TRUE;
    for (guint i = 0; i < ctx->user_rows->len; i++) {
        adw_preferences_group_remove(ctx->users_list_group, GTK_WIDGET(g_ptr_array_index(ctx->user_rows, i)));
    }
    g_ptr_array_set_size(ctx->user_rows, 0);

    gboolean current_is_admin = is_user_in_wheel(ctx->current_user);
    g_autofree char *passwd = NULL;
    if (!g_file_get_contents("/etc/passwd", &passwd, NULL, NULL)) {
        ctx->syncing = FALSE;
        return;
    }

    g_auto(GStrv) lines = g_strsplit(passwd, "\n", -1);
    for (int i = 0; lines[i]; i++) {
        if (!lines[i][0]) continue;
        g_auto(GStrv) f = g_strsplit(lines[i], ":", 7);
        if (!f[0] || !f[1] || !f[2] || !f[3] || !f[4]) continue;
        long uid = strtol(f[2], NULL, 10);
        if (uid < 1000 || uid >= 60000 || g_strcmp0(f[0], "nobody") == 0) continue;

        const char *uname = f[0];
        const char *gecos = (f[4][0]) ? f[4] : uname;
        gboolean u_admin = is_user_in_wheel(uname);

        AdwActionRow *row = ADW_ACTION_ROW(adw_action_row_new());
        adw_preferences_row_set_title(ADW_PREFERENCES_ROW(row), gecos);
        g_autofree char *sub = g_strdup_printf("@%s · %s", uname, u_admin ? "Administrator" : "Standard User");
        adw_action_row_set_subtitle(row, sub);

        AdwAvatar *av = ADW_AVATAR(adw_avatar_new(34, uname, TRUE));
        apply_avatar_to_widget(av, uname);
        adw_action_row_add_prefix(row, GTK_WIDGET(av));

        if (current_is_admin) {
            GtkWidget *role_lbl = gtk_label_new("Admin");
            gtk_widget_add_css_class(role_lbl, "dim-label");
            GtkSwitch *sw = GTK_SWITCH(gtk_switch_new());
            gtk_widget_set_valign(GTK_WIDGET(sw), GTK_ALIGN_CENTER);
            gtk_switch_set_active(sw, u_admin);
            gtk_widget_set_tooltip_text(GTK_WIDGET(sw), "Grant or revoke Administrator (sudo) access");
            if (g_strcmp0(uname, ctx->current_user) == 0) {
                gtk_widget_set_sensitive(GTK_WIDGET(sw), FALSE);
            } else {
                g_object_set_data_full(G_OBJECT(sw), "target-user", g_strdup(uname), g_free);
                g_signal_connect(sw, "notify::active", G_CALLBACK(on_user_admin_toggled), ctx);
            }
            adw_action_row_add_suffix(row, role_lbl);
            adw_action_row_add_suffix(row, GTK_WIDGET(sw));

            if (g_strcmp0(uname, ctx->current_user) != 0) {
                GtkWidget *del_btn = gtk_button_new();
                gtk_button_set_child(GTK_BUTTON(del_btn), arcade_system_icon("trash", 16));
                gtk_widget_add_css_class(del_btn, "flat");
                gtk_widget_set_valign(del_btn, GTK_ALIGN_CENTER);
                gtk_widget_set_tooltip_text(del_btn, "Delete User");
                g_object_set_data_full(G_OBJECT(del_btn), "target-user", g_strdup(uname), g_free);
                g_signal_connect(del_btn, "clicked", G_CALLBACK(on_user_delete_clicked), ctx);
                adw_action_row_add_suffix(row, del_btn);
            }
        }

        adw_preferences_group_add(ctx->users_list_group, GTK_WIDGET(row));
        g_ptr_array_add(ctx->user_rows, row);
    }
    ctx->syncing = FALSE;
}

static gboolean is_valid_username(const char *u) {
    if (!u || !u[0]) return FALSE;
    if (!(g_ascii_islower(u[0]) || u[0] == '_')) return FALSE;
    for (int i = 1; u[i]; i++) {
        if (i >= 32) return FALSE;
        if (!(g_ascii_islower(u[i]) || g_ascii_isdigit(u[i]) || u[i] == '_' || u[i] == '-')) return FALSE;
    }
    return TRUE;
}

static void on_create_user_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    AppCtx *ctx = user_data;
    if (!is_user_in_wheel(ctx->current_user)) {
        adw_action_row_set_subtitle(ctx->new_user_status_row, "Administrator privileges required to create users.");
        return;
    }

    const char *fullname = gtk_editable_get_text(GTK_EDITABLE(ctx->new_user_fullname));
    const char *uname = gtk_editable_get_text(GTK_EDITABLE(ctx->new_user_name));
    const char *pass = gtk_editable_get_text(GTK_EDITABLE(ctx->new_user_pass));
    const char *confirm = gtk_editable_get_text(GTK_EDITABLE(ctx->new_user_confirm));
    guint role_idx = adw_combo_row_get_selected(ctx->new_user_role);
    const char *groups = (role_idx == 1)
        ? "wheel,audio,video,network,storage,optical,lp,power,users"
        : "audio,video,network,storage,optical,users";

    if (!is_valid_username(uname)) {
        adw_action_row_set_subtitle(ctx->new_user_status_row, "Invalid username (use lowercase letters, digits, _ or -).");
        return;
    }
    if (!pass || !pass[0]) {
        adw_action_row_set_subtitle(ctx->new_user_status_row, "Password cannot be empty.");
        return;
    }
    if (g_strcmp0(pass, confirm) != 0) {
        adw_action_row_set_subtitle(ctx->new_user_status_row, "Passwords do not match.");
        return;
    }

    const char *gecos = (fullname && fullname[0]) ? fullname : uname;
    const char *argv[] = {
        "pkexec", "sh", "-c",
        "useradd -m -s /bin/zsh -c \"$2\" -G \"$3\" \"$1\" && chpasswd",
        "_", uname, gecos, groups, NULL
    };
    g_autoptr(GError) err = NULL;
    g_autoptr(GSubprocess) proc = g_subprocess_newv(
        argv, G_SUBPROCESS_FLAGS_STDIN_PIPE | G_SUBPROCESS_FLAGS_STDERR_PIPE, &err);
    if (!proc) {
        adw_action_row_set_subtitle(ctx->new_user_status_row, err ? err->message : "Failed to launch pkexec.");
        return;
    }
    g_autofree char *pw_input = g_strdup_printf("%s:%s\n", uname, pass);
    g_autofree char *stderr_buf = NULL;
    if (!g_subprocess_communicate_utf8(proc, pw_input, NULL, NULL, &stderr_buf, &err) ||
        !g_subprocess_get_successful(proc)) {
        adw_action_row_set_subtitle(ctx->new_user_status_row,
                                    (stderr_buf && stderr_buf[0]) ? stderr_buf : "Could not create user.");
        return;
    }

    gtk_editable_set_text(GTK_EDITABLE(ctx->new_user_fullname), "");
    gtk_editable_set_text(GTK_EDITABLE(ctx->new_user_name), "");
    gtk_editable_set_text(GTK_EDITABLE(ctx->new_user_pass), "");
    gtk_editable_set_text(GTK_EDITABLE(ctx->new_user_confirm), "");
    g_autofree char *ok_msg = g_strdup_printf("Created %s (%s).", uname, role_idx == 1 ? "Administrator" : "Standard");
    adw_action_row_set_subtitle(ctx->new_user_status_row, ok_msg);
    refresh_users_list(ctx);
}

/* --- UI Pages --- */
static void build_pages(AppCtx *ctx) {
    /* 0. Quick Settings (KDE-style landing page) */
    AdwPreferencesPage *q_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *q_theme_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(q_theme_grp, "Theme");

    AdwActionRow *q_scheme_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(q_scheme_row), "Color Scheme");
    adw_action_row_set_subtitle(q_scheme_row, "Instantly switch desktop and app theme");
    GtkWidget *q_scheme_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(q_scheme_box, "linked");
    gtk_widget_set_valign(q_scheme_box, GTK_ALIGN_CENTER);
    ctx->q_btn_light = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Light"));
    ctx->q_btn_dark = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Dark"));
    ctx->q_btn_custom = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Custom"));
    gtk_toggle_button_set_group(ctx->q_btn_dark, ctx->q_btn_light);
    gtk_toggle_button_set_group(ctx->q_btn_custom, ctx->q_btn_light);
    g_signal_connect(ctx->q_btn_light, "toggled", G_CALLBACK(on_theme_light), ctx);
    g_signal_connect(ctx->q_btn_dark, "toggled", G_CALLBACK(on_theme_dark), ctx);
    g_signal_connect(ctx->q_btn_custom, "toggled", G_CALLBACK(on_theme_custom), ctx);
    gtk_box_append(GTK_BOX(q_scheme_box), GTK_WIDGET(ctx->q_btn_light));
    gtk_box_append(GTK_BOX(q_scheme_box), GTK_WIDGET(ctx->q_btn_dark));
    gtk_box_append(GTK_BOX(q_scheme_box), GTK_WIDGET(ctx->q_btn_custom));
    adw_action_row_add_suffix(q_scheme_row, q_scheme_box);
    adw_preferences_group_add(q_theme_grp, GTK_WIDGET(q_scheme_row));

    AdwActionRow *q_anim_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(q_anim_row), "Animation Speed");
    adw_action_row_set_subtitle(q_anim_row, "Instant (0.25x) to Slow (2.00x)");
    GtkWidget *q_anim_box = NULL;
    ctx->q_anim_scale = make_slider(0.25, 3.0, 0.05, 1.0, &ctx->q_anim_lbl, "1.00x", &q_anim_box);
    g_signal_connect(ctx->q_anim_scale, "value-changed", G_CALLBACK(on_anim_slider_changed), ctx);
    adw_action_row_add_suffix(q_anim_row, q_anim_box);
    adw_preferences_group_add(q_theme_grp, GTK_WIDGET(q_anim_row));
    adw_preferences_page_add(q_page, q_theme_grp);

    AdwPreferencesGroup *q_links_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(q_links_grp, "Most Used Pages");
    const struct {
        const char *label;
        const char *sub;
        const char *icon;
        const char *target;
    } quick_links[] = {
        {"Wallpaper", "Desktop and lock screen backgrounds", "wallpaper", "wallpaper"},
        {"Display & Monitor", "Resolution, refresh rate, scale, and brightness", "display", "displays"},
        {"Mouse & Touchpad", "Cursor size, pointer speed, and scrolling", "mouse", "input"},
        {"Desktop & Dock", "Dock visibility, alignment, and icon size", "dock", "dock"},
        {"About this System", "OS, kernel, CPU, memory, and hardware details", "about", "about"},
    };
    for (guint i = 0; i < G_N_ELEMENTS(quick_links); i++) {
        AdwActionRow *r = ADW_ACTION_ROW(adw_action_row_new());
        adw_preferences_row_set_use_markup(ADW_PREFERENCES_ROW(r), FALSE);
        adw_preferences_row_set_title(ADW_PREFERENCES_ROW(r), quick_links[i].label);
        adw_action_row_set_subtitle(r, quick_links[i].sub);
        gtk_list_box_row_set_activatable(GTK_LIST_BOX_ROW(r), TRUE);
        adw_action_row_add_prefix(r, arcade_system_icon(quick_links[i].icon, 18));
        adw_action_row_add_suffix(r, arcade_system_icon("chevron-right", 14));
        g_object_set_data(G_OBJECT(r), "target-page", (gpointer)quick_links[i].target);
        g_signal_connect(r, "activated", G_CALLBACK(on_quick_row_activated), ctx);
        adw_preferences_group_add(q_links_grp, GTK_WIDGET(r));
    }
    adw_preferences_page_add(q_page, q_links_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(q_page), "quick");

    /* 1. Mouse & Touchpad */
    AdwPreferencesPage *input_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *ptr_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(ptr_grp, "Pointer & Cursor");

    AdwActionRow *spd_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_use_markup(ADW_PREFERENCES_ROW(spd_row), FALSE);
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(spd_row), "Pointer Speed");
    adw_action_row_set_subtitle(spd_row, "Mouse & touchpad acceleration speed");
    GtkWidget *spd_box = NULL;
    ctx->cursor_speed_slider = make_slider(-1.0, 1.0, 0.1, 0.0, &ctx->cursor_speed_lbl, "+0.0", &spd_box);
    g_signal_connect(ctx->cursor_speed_slider, "value-changed", G_CALLBACK(on_cursor_speed_changed), ctx);
    adw_action_row_add_suffix(spd_row, spd_box);
    adw_preferences_group_add(ptr_grp, GTK_WIDGET(spd_row));

    ctx->cursor_size_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->cursor_size_row), "Cursor Size");
    const char *cs_labels[] = {"16 px (Small)", "24 px (Default)", "32 px (Medium)", "48 px (Large)", "64 px (Extra Large)", NULL};
    adw_combo_row_set_model(ctx->cursor_size_row, G_LIST_MODEL(gtk_string_list_new(cs_labels)));
    adw_combo_row_set_selected(ctx->cursor_size_row, 1);
    g_signal_connect(ctx->cursor_size_row, "notify::selected", G_CALLBACK(on_cursor_size_selected), ctx);
    adw_preferences_group_add(ptr_grp, GTK_WIDGET(ctx->cursor_size_row));
    adw_preferences_page_add(input_page, ptr_grp);

    AdwPreferencesGroup *tp_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(tp_grp, "Touchpad & Keyboard");
    ctx->nat_scroll_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->nat_scroll_sw), "Natural Scrolling");
    g_signal_connect(ctx->nat_scroll_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(tp_grp, GTK_WIDGET(ctx->nat_scroll_sw));

    ctx->tap_click_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->tap_click_sw), "Tap to Click");
    g_signal_connect(ctx->tap_click_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(tp_grp, GTK_WIDGET(ctx->tap_click_sw));

    ctx->kb_layout_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->kb_layout_row), "Keyboard Layout");
    g_autoptr(GtkStringList) kb_sl = gtk_string_list_new(NULL);
    for (guint i = 0; i < G_N_ELEMENTS(KB_LABELS); i++) gtk_string_list_append(kb_sl, KB_LABELS[i]);
    adw_combo_row_set_model(ctx->kb_layout_row, G_LIST_MODEL(kb_sl));
    g_signal_connect(ctx->kb_layout_row, "notify::selected", G_CALLBACK(on_kb_layout_selected), ctx);
    adw_preferences_group_add(tp_grp, GTK_WIDGET(ctx->kb_layout_row));
    adw_preferences_page_add(input_page, tp_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(input_page), "input");

    /* 2. Sound */
    AdwPreferencesPage *sound_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *sound_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(sound_grp, "Output");
    AdwActionRow *vol_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(vol_row), "Output Volume");
    GtkWidget *vol_box = NULL;
    ctx->vol_slider = make_slider(0, 100, 2, 50, &ctx->vol_lbl, "50%", &vol_box);
    g_signal_connect(ctx->vol_slider, "value-changed", G_CALLBACK(on_vol_slider_changed), ctx);
    ctx->mute_btn = GTK_TOGGLE_BUTTON(gtk_toggle_button_new());
    gtk_button_set_child(GTK_BUTTON(ctx->mute_btn), arcade_system_icon("volume-mute", 16));
    gtk_widget_set_tooltip_text(GTK_WIDGET(ctx->mute_btn), "Mute");
    gtk_widget_set_valign(GTK_WIDGET(ctx->mute_btn), GTK_ALIGN_CENTER);
    g_signal_connect(ctx->mute_btn, "toggled", G_CALLBACK(on_mute_toggled), ctx);
    gtk_box_append(GTK_BOX(vol_box), GTK_WIDGET(ctx->mute_btn));
    adw_action_row_add_suffix(vol_row, vol_box);
    adw_preferences_group_add(sound_grp, GTK_WIDGET(vol_row));
    adw_preferences_page_add(sound_page, sound_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(sound_page), "sound");

    /* 3. Display & Monitor */
    AdwPreferencesPage *disp_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *disp_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(disp_grp, "Display Configuration");

    ctx->disp_out_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->disp_out_row), "Active Output");
    adw_action_row_set_subtitle(ctx->disp_out_row, "Detecting...");
    adw_preferences_group_add(disp_grp, GTK_WIDGET(ctx->disp_out_row));

    ctx->disp_res_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_use_markup(ADW_PREFERENCES_ROW(ctx->disp_res_row), FALSE);
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->disp_res_row), "Resolution & Refresh Rate");
    adw_preferences_group_add(disp_grp, GTK_WIDGET(ctx->disp_res_row));

    ctx->disp_scale_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->disp_scale_row), "Display Scale");
    g_autoptr(GtkStringList) sc_sl = gtk_string_list_new(NULL);
    for (guint i = 0; i < G_N_ELEMENTS(SCALE_LABELS); i++) gtk_string_list_append(sc_sl, SCALE_LABELS[i]);
    adw_combo_row_set_model(ctx->disp_scale_row, G_LIST_MODEL(sc_sl));
    adw_combo_row_set_selected(ctx->disp_scale_row, 0);
    adw_preferences_group_add(disp_grp, GTK_WIDGET(ctx->disp_scale_row));

    AdwActionRow *disp_apply_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(disp_apply_row), "Apply Display Settings");
    GtkWidget *disp_apply_btn = gtk_button_new_with_label("Apply");
    gtk_widget_set_valign(disp_apply_btn, GTK_ALIGN_CENTER);
    gtk_widget_add_css_class(disp_apply_btn, "suggested-action");
    g_signal_connect(disp_apply_btn, "clicked", G_CALLBACK(on_display_apply_clicked), ctx);
    adw_action_row_add_suffix(disp_apply_row, disp_apply_btn);
    adw_preferences_group_add(disp_grp, GTK_WIDGET(disp_apply_row));
    adw_preferences_page_add(disp_page, disp_grp);

    AdwPreferencesGroup *br_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(br_grp, "Brightness");
    AdwActionRow *br_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(br_row), "Screen Brightness");
    GtkWidget *br_box = NULL;
    ctx->bright_slider = make_slider(5, 100, 5, 100, &ctx->bright_lbl, "100%", &br_box);
    g_signal_connect(ctx->bright_slider, "value-changed", G_CALLBACK(on_bright_slider_changed), ctx);
    adw_action_row_add_suffix(br_row, br_box);
    adw_preferences_group_add(br_grp, GTK_WIDGET(br_row));
    adw_preferences_page_add(disp_page, br_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(disp_page), "displays");

    /* 4. Bluetooth */
    AdwPreferencesPage *bt_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *bt_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->bt_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->bt_sw), "Bluetooth");
    g_signal_connect(ctx->bt_sw, "notify::active", G_CALLBACK(on_bt_toggled), ctx);
    adw_preferences_group_add(bt_grp, GTK_WIDGET(ctx->bt_sw));
    adw_preferences_page_add(bt_page, bt_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(bt_page), "bluetooth");

    /* 5. Wi-Fi & Internet */
    AdwPreferencesPage *wifi_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *wifi_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->wifi_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->wifi_sw), "Wi-Fi");
    g_signal_connect(ctx->wifi_sw, "notify::active", G_CALLBACK(on_wifi_toggled), ctx);
    adw_preferences_group_add(wifi_grp, GTK_WIDGET(ctx->wifi_sw));
    adw_preferences_page_add(wifi_page, wifi_grp);

    ctx->wifi_net_group = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(ctx->wifi_net_group, "Available Networks");
    GtkWidget *scan_btn = gtk_button_new_with_label("Scan");
    gtk_widget_add_css_class(scan_btn, "flat");
    g_signal_connect(scan_btn, "clicked", G_CALLBACK(on_wifi_scan_clicked), ctx);
    adw_preferences_group_set_header_suffix(ctx->wifi_net_group, scan_btn);
    adw_preferences_page_add(wifi_page, ctx->wifi_net_group);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(wifi_page), "wifi");

    /* 6. Appearance & Style (with Apply / Reset) */
    AdwPreferencesPage *app_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *style_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(style_grp, "Style & Theme");

    AdwActionRow *scheme_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(scheme_row), "Color Scheme");
    GtkWidget *scheme_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(scheme_box, "linked");
    gtk_widget_set_valign(scheme_box, GTK_ALIGN_CENTER);
    ctx->btn_light = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Light"));
    ctx->btn_dark = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Dark"));
    ctx->btn_custom = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Custom"));
    gtk_toggle_button_set_group(ctx->btn_dark, ctx->btn_light);
    gtk_toggle_button_set_group(ctx->btn_custom, ctx->btn_light);
    g_signal_connect(ctx->btn_light, "toggled", G_CALLBACK(on_theme_light), ctx);
    g_signal_connect(ctx->btn_dark, "toggled", G_CALLBACK(on_theme_dark), ctx);
    g_signal_connect(ctx->btn_custom, "toggled", G_CALLBACK(on_theme_custom), ctx);
    gtk_box_append(GTK_BOX(scheme_box), GTK_WIDGET(ctx->btn_light));
    gtk_box_append(GTK_BOX(scheme_box), GTK_WIDGET(ctx->btn_dark));
    gtk_box_append(GTK_BOX(scheme_box), GTK_WIDGET(ctx->btn_custom));
    adw_action_row_add_suffix(scheme_row, scheme_box);
    adw_preferences_group_add(style_grp, GTK_WIDGET(scheme_row));

    AdwActionRow *accent_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(accent_row), "Accent Color");
    GtkWidget *accent_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8);
    gtk_widget_set_valign(accent_box, GTK_ALIGN_CENTER);
    for (guint i = 0; i < G_N_ELEMENTS(ACCENTS); i++) {
        GtkWidget *btn = gtk_button_new();
        gtk_widget_set_tooltip_text(btn, ACCENTS[i].name);
        gtk_widget_add_css_class(btn, "accent-dot");
        g_autofree char *css_str = g_strdup_printf("button { background: %s; }", ACCENTS[i].hex);
        g_autoptr(GtkCssProvider) p = gtk_css_provider_new();
        gtk_css_provider_load_from_string(p, css_str);
        G_GNUC_BEGIN_IGNORE_DEPRECATIONS
        gtk_style_context_add_provider(gtk_widget_get_style_context(btn),
                                       GTK_STYLE_PROVIDER(p),
                                       GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
        G_GNUC_END_IGNORE_DEPRECATIONS
        g_object_set_data(G_OBJECT(btn), "hue", GINT_TO_POINTER(ACCENTS[i].hue));
        g_signal_connect(btn, "clicked", G_CALLBACK(on_accent_clicked), ctx);
        gtk_box_append(GTK_BOX(accent_box), btn);
        ctx->accent_btns[i] = GTK_BUTTON(btn);
    }
    adw_action_row_add_suffix(accent_row, accent_box);
    adw_preferences_group_add(style_grp, GTK_WIDGET(accent_row));
    adw_preferences_page_add(app_page, style_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(app_page), "appearance");

    /* 7. Wallpaper */
    AdwPreferencesPage *wp_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *wp_ctrl = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    AdwActionRow *wp_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(wp_row), "Target");

    GtkWidget *wp_linked = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(wp_linked, "linked");
    gtk_widget_set_valign(wp_linked, GTK_ALIGN_CENTER);
    ctx->wp_btn_desktop = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Desktop"));
    ctx->wp_btn_lock = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label("Lock Screen"));
    gtk_toggle_button_set_group(ctx->wp_btn_lock, ctx->wp_btn_desktop);
    g_object_set_data(G_OBJECT(ctx->wp_btn_desktop), "wp-target", (gpointer)"desktop");
    g_object_set_data(G_OBJECT(ctx->wp_btn_lock), "wp-target", (gpointer)"lockscreen");
    g_signal_connect(ctx->wp_btn_desktop, "toggled", G_CALLBACK(on_wp_target), ctx);
    g_signal_connect(ctx->wp_btn_lock, "toggled", G_CALLBACK(on_wp_target), ctx);
    gtk_box_append(GTK_BOX(wp_linked), GTK_WIDGET(ctx->wp_btn_desktop));
    gtk_box_append(GTK_BOX(wp_linked), GTK_WIDGET(ctx->wp_btn_lock));
    adw_action_row_add_suffix(wp_row, wp_linked);

    GtkWidget *add_wp_btn = gtk_button_new_with_label("Add Photo");
    gtk_widget_set_valign(add_wp_btn, GTK_ALIGN_CENTER);
    gtk_widget_add_css_class(add_wp_btn, "suggested-action");
    g_signal_connect(add_wp_btn, "clicked", G_CALLBACK(on_wp_add_clicked), ctx);
    adw_action_row_add_suffix(wp_row, add_wp_btn);
    adw_preferences_group_add(wp_ctrl, GTK_WIDGET(wp_row));
    adw_preferences_page_add(wp_page, wp_ctrl);

    AdwPreferencesGroup *wp_grid_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(wp_grid_grp, "Wallpapers");
    ctx->wp_flow = GTK_FLOW_BOX(gtk_flow_box_new());
    gtk_flow_box_set_max_children_per_line(ctx->wp_flow, 3);
    gtk_flow_box_set_min_children_per_line(ctx->wp_flow, 2);
    gtk_flow_box_set_column_spacing(ctx->wp_flow, 12);
    gtk_flow_box_set_row_spacing(ctx->wp_flow, 12);
    gtk_flow_box_set_selection_mode(ctx->wp_flow, GTK_SELECTION_NONE);
    gtk_flow_box_set_homogeneous(ctx->wp_flow, TRUE);
    adw_preferences_group_add(wp_grid_grp, GTK_WIDGET(ctx->wp_flow));
    adw_preferences_page_add(wp_page, wp_grid_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(wp_page), "wallpaper");

    /* 8. Animations */
    AdwPreferencesPage *anim_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *anim_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(anim_grp, "Window & Shell Animations");

    AdwActionRow *anim_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(anim_row), "Animation Speed");
    adw_action_row_set_subtitle(anim_row, "0.25x (Instant) to 3.00x (Very Slow)");
    GtkWidget *anim_box = NULL;
    ctx->anim_slider = make_slider(0.25, 3.0, 0.05, 1.0, &ctx->anim_val_lbl, "1.00x", &anim_box);
    g_signal_connect(ctx->anim_slider, "value-changed", G_CALLBACK(on_anim_slider_changed), ctx);
    adw_action_row_add_suffix(anim_row, anim_box);
    adw_preferences_group_add(anim_grp, GTK_WIDGET(anim_row));

    ctx->min_anim_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->min_anim_row), "Minimize Animation");
    g_autoptr(GtkStringList) min_sl = gtk_string_list_new(NULL);
    for (guint i = 0; i < G_N_ELEMENTS(MIN_ANIM_LABELS); i++) gtk_string_list_append(min_sl, MIN_ANIM_LABELS[i]);
    adw_combo_row_set_model(ctx->min_anim_row, G_LIST_MODEL(min_sl));
    g_signal_connect(ctx->min_anim_row, "notify::selected", G_CALLBACK(on_min_anim_selected), ctx);
    adw_preferences_group_add(anim_grp, GTK_WIDGET(ctx->min_anim_row));

    ctx->open_anim_row = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->open_anim_row), "Open / Close Animation");
    g_autoptr(GtkStringList) open_sl = gtk_string_list_new(NULL);
    for (guint i = 0; i < G_N_ELEMENTS(OPEN_ANIM_LABELS); i++) gtk_string_list_append(open_sl, OPEN_ANIM_LABELS[i]);
    adw_combo_row_set_model(ctx->open_anim_row, G_LIST_MODEL(open_sl));
    g_signal_connect(ctx->open_anim_row, "notify::selected", G_CALLBACK(on_open_anim_selected), ctx);
    adw_preferences_group_add(anim_grp, GTK_WIDGET(ctx->open_anim_row));
    adw_preferences_page_add(anim_page, anim_grp);

    AdwPreferencesGroup *wob_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(wob_grp, "Wobbly Windows");
    ctx->wobbly_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->wobbly_sw), "Enable Wobbly Windows");
    adw_action_row_set_subtitle(ADW_ACTION_ROW(ctx->wobbly_sw), "Spring physics when dragging windows");
    g_signal_connect(ctx->wobbly_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(wob_grp, GTK_WIDGET(ctx->wobbly_sw));

    AdwActionRow *spr_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(spr_row), "Spring Stiffness");
    adw_action_row_set_subtitle(spr_row, "Higher values make windows snap faster");
    GtkWidget *spr_box = NULL;
    ctx->wobbly_spring_slider = make_slider(2.0, 16.0, 0.5, 8.0, &ctx->wobbly_spring_lbl, "8.0", &spr_box);
    g_signal_connect(ctx->wobbly_spring_slider, "value-changed", G_CALLBACK(on_wobbly_spring_changed), ctx);
    adw_action_row_add_suffix(spr_row, spr_box);
    adw_preferences_group_add(wob_grp, GTK_WIDGET(spr_row));

    AdwActionRow *fric_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(fric_row), "Wobble Damping (Friction)");
    adw_action_row_set_subtitle(fric_row, "Lower values wobble longer");
    GtkWidget *fric_box = NULL;
    ctx->wobbly_fric_slider = make_slider(1.0, 8.0, 0.5, 3.0, &ctx->wobbly_fric_lbl, "3.0", &fric_box);
    g_signal_connect(ctx->wobbly_fric_slider, "value-changed", G_CALLBACK(on_wobbly_fric_changed), ctx);
    adw_action_row_add_suffix(fric_row, fric_box);
    adw_preferences_group_add(wob_grp, GTK_WIDGET(fric_row));
    adw_preferences_page_add(anim_page, wob_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(anim_page), "animations");

    /* 9. Desktop & Dock */
    AdwPreferencesPage *dock_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *dock_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(dock_grp, "Dock");

    AdwActionRow *vis_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(vis_row), "Dock Visibility");
    GtkWidget *vis_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(vis_box, "linked");
    gtk_widget_set_valign(vis_box, GTK_ALIGN_CENTER);
    for (guint i = 0; i < G_N_ELEMENTS(VIS_OPTIONS); i++) {
        GtkToggleButton *b = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label(VIS_OPTIONS[i].label));
        if (i > 0) gtk_toggle_button_set_group(b, ctx->vis_btns[0]);
        g_object_set_data(G_OBJECT(b), "vis-id", (gpointer)VIS_OPTIONS[i].id);
        g_signal_connect(b, "toggled", G_CALLBACK(on_dock_vis), ctx);
        gtk_box_append(GTK_BOX(vis_box), GTK_WIDGET(b));
        ctx->vis_btns[i] = b;
    }
    adw_action_row_add_suffix(vis_row, vis_box);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(vis_row));

    AdwActionRow *al_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(al_row), "Dock Alignment");
    GtkWidget *al_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(al_box, "linked");
    gtk_widget_set_valign(al_box, GTK_ALIGN_CENTER);
    const char *align_ids[] = {"left", "center", "right"};
    const char *align_lbls[] = {"Left", "Center", "Right"};
    for (guint i = 0; i < 3; i++) {
        GtkToggleButton *b = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label(align_lbls[i]));
        if (i > 0) gtk_toggle_button_set_group(b, ctx->align_btns[0]);
        g_object_set_data(G_OBJECT(b), "align-id", (gpointer)align_ids[i]);
        g_signal_connect(b, "toggled", G_CALLBACK(on_dock_align), ctx);
        gtk_box_append(GTK_BOX(al_box), GTK_WIDGET(b));
        ctx->align_btns[i] = b;
    }
    adw_action_row_add_suffix(al_row, al_box);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(al_row));

    ctx->dock_merged_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_merged_sw), "Merged to Bottom Edge");
    g_signal_connect(ctx->dock_merged_sw, "notify::active", G_CALLBACK(on_dock_sw), ctx);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(ctx->dock_merged_sw));

    ctx->dock_glass_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_glass_sw), "Translucent Glass");
    g_signal_connect(ctx->dock_glass_sw, "notify::active", G_CALLBACK(on_dock_sw), ctx);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(ctx->dock_glass_sw));

    ctx->dock_mag_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_mag_sw), "Magnification");
    g_signal_connect(ctx->dock_mag_sw, "notify::active", G_CALLBACK(on_dock_sw), ctx);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(ctx->dock_mag_sw));

    ctx->dock_size_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_size_row), "Icon Size");
    adw_action_row_set_subtitle(ctx->dock_size_row, "48 px");
    ctx->dock_size_slider = GTK_SCALE(gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, 36, 68, 2));
    gtk_widget_set_size_request(GTK_WIDGET(ctx->dock_size_slider), 180, -1);
    gtk_widget_set_valign(GTK_WIDGET(ctx->dock_size_slider), GTK_ALIGN_CENTER);
    gtk_scale_set_draw_value(ctx->dock_size_slider, FALSE);
    g_signal_connect(ctx->dock_size_slider, "value-changed", G_CALLBACK(on_dock_size_changed), ctx);
    adw_action_row_add_suffix(ctx->dock_size_row, GTK_WIDGET(ctx->dock_size_slider));
    adw_preferences_group_add(dock_grp, GTK_WIDGET(ctx->dock_size_row));
    adw_preferences_page_add(dock_page, dock_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(dock_page), "dock");

    /* 10. Screen Locking */
    AdwPreferencesPage *lock_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *lock_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->lock_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->lock_row), "Lock Screen Wallpaper");
    GtkWidget *lock_btn = gtk_button_new_with_label("Lock Now");
    gtk_widget_set_valign(lock_btn, GTK_ALIGN_CENTER);
    gtk_widget_add_css_class(lock_btn, "suggested-action");
    g_signal_connect(lock_btn, "clicked", G_CALLBACK(on_lock_now), ctx);
    adw_action_row_add_suffix(ctx->lock_row, lock_btn);
    adw_preferences_group_add(lock_grp, GTK_WIDGET(ctx->lock_row));
    adw_preferences_page_add(lock_page, lock_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(lock_page), "lockscreen");

    /* 11. Date & Time */
    AdwPreferencesPage *dt_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *dt_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->clock_24_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->clock_24_sw), "24-Hour Time");
    g_signal_connect(ctx->clock_24_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(dt_grp, GTK_WIDGET(ctx->clock_24_sw));
    adw_preferences_page_add(dt_page, dt_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(dt_page), "datetime");

    /* 11b. Users & Accounts (Profile Picture + Admin/Standard User Management) */
    AdwPreferencesPage *users_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());

    AdwPreferencesGroup *cur_user_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(cur_user_grp, "Your Account");
    ctx->user_profile_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->user_profile_row), ctx->current_user);
    ctx->user_avatar = ADW_AVATAR(adw_avatar_new(48, ctx->current_user, TRUE));
    adw_action_row_add_prefix(ctx->user_profile_row, GTK_WIDGET(ctx->user_avatar));

    GtkWidget *pic_btn = gtk_button_new_with_label("Change Picture");
    gtk_widget_set_valign(pic_btn, GTK_ALIGN_CENTER);
    g_signal_connect(pic_btn, "clicked", G_CALLBACK(on_choose_avatar_clicked), ctx);
    GtkWidget *rm_pic_btn = gtk_button_new_with_label("Remove");
    gtk_widget_add_css_class(rm_pic_btn, "flat");
    gtk_widget_set_valign(rm_pic_btn, GTK_ALIGN_CENTER);
    g_signal_connect(rm_pic_btn, "clicked", G_CALLBACK(on_remove_avatar_clicked), ctx);
    adw_action_row_add_suffix(ctx->user_profile_row, pic_btn);
    adw_action_row_add_suffix(ctx->user_profile_row, rm_pic_btn);
    adw_preferences_group_add(cur_user_grp, GTK_WIDGET(ctx->user_profile_row));
    adw_preferences_page_add(users_page, cur_user_grp);

    ctx->users_list_group = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(ctx->users_list_group, "Other & System Accounts");
    adw_preferences_group_set_description(ctx->users_list_group, "Only Administrators (wheel) can use sudo or create accounts.");
    adw_preferences_page_add(users_page, ctx->users_list_group);

    AdwPreferencesGroup *create_user_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(create_user_grp, "Create New User");
    gboolean cur_is_admin = is_user_in_wheel(ctx->current_user);
    gtk_widget_set_sensitive(GTK_WIDGET(create_user_grp), cur_is_admin);

    ctx->new_user_fullname = ADW_ENTRY_ROW(adw_entry_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_fullname), "Full Name");
    ctx->new_user_name = ADW_ENTRY_ROW(adw_entry_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_name), "Username");

    ctx->new_user_role = ADW_COMBO_ROW(adw_combo_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_role), "Account Type");
    const char *const role_labels[] = {"Standard (No sudo)", "Administrator (sudo)", NULL};
    adw_combo_row_set_model(ctx->new_user_role, G_LIST_MODEL(gtk_string_list_new(role_labels)));

    ctx->new_user_pass = ADW_PASSWORD_ENTRY_ROW(adw_password_entry_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_pass), "Password");
    ctx->new_user_confirm = ADW_PASSWORD_ENTRY_ROW(adw_password_entry_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_confirm), "Confirm Password");

    ctx->new_user_status_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->new_user_status_row), "Create Account");
    adw_action_row_set_subtitle(ctx->new_user_status_row, cur_is_admin ? "Ready" : "Administrator access required");
    GtkWidget *create_btn = gtk_button_new_with_label("Create");
    gtk_widget_add_css_class(create_btn, "suggested-action");
    gtk_widget_set_valign(create_btn, GTK_ALIGN_CENTER);
    g_signal_connect(create_btn, "clicked", G_CALLBACK(on_create_user_clicked), ctx);
    adw_action_row_add_suffix(ctx->new_user_status_row, create_btn);

    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_fullname));
    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_name));
    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_role));
    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_pass));
    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_confirm));
    adw_preferences_group_add(create_user_grp, GTK_WIDGET(ctx->new_user_status_row));
    adw_preferences_page_add(users_page, create_user_grp);

    refresh_current_avatar(ctx);
    refresh_users_list(ctx);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(users_page), "users");

    /* 12. About this System (KDE-inspired Software + Hardware + Copy Details) */
    AdwPreferencesPage *about_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());

    AdwPreferencesGroup *sw_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(sw_grp, "Software");
    GtkWidget *copy_btn = gtk_button_new_with_label("Copy Details");
    gtk_widget_add_css_class(copy_btn, "flat");
    g_signal_connect(copy_btn, "clicked", G_CALLBACK(on_copy_details_clicked), ctx);
    adw_preferences_group_set_header_suffix(sw_grp, copy_btn);

    AdwActionRow *os_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(os_row), "Operating System");
    adw_action_row_set_subtitle(os_row, "Arcade Linux (Arcade Candy Desktop)");
    AdwActionRow *plat_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(plat_row), "Graphics Platform");
    adw_action_row_set_subtitle(plat_row, "Wayland (Wayfire Compositor)");
    ctx->about_kernel_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_kernel_row), "Kernel Version");
    ctx->about_user_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_user_row), "User");
    adw_preferences_group_add(sw_grp, GTK_WIDGET(os_row));
    adw_preferences_group_add(sw_grp, GTK_WIDGET(plat_row));
    adw_preferences_group_add(sw_grp, GTK_WIDGET(ctx->about_kernel_row));
    adw_preferences_group_add(sw_grp, GTK_WIDGET(ctx->about_user_row));
    adw_preferences_page_add(about_page, sw_grp);

    AdwPreferencesGroup *hw_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(hw_grp, "Hardware");
    ctx->about_cpu_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_cpu_row), "Processors");
    ctx->about_mem_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_mem_row), "Memory");
    ctx->about_gpu_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_gpu_row), "Graphics");
    ctx->about_hw_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_hw_row), "Device");
    ctx->about_load_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_load_row), "Live Load");
    adw_preferences_group_add(hw_grp, GTK_WIDGET(ctx->about_cpu_row));
    adw_preferences_group_add(hw_grp, GTK_WIDGET(ctx->about_mem_row));
    adw_preferences_group_add(hw_grp, GTK_WIDGET(ctx->about_gpu_row));
    adw_preferences_group_add(hw_grp, GTK_WIDGET(ctx->about_hw_row));
    adw_preferences_group_add(hw_grp, GTK_WIDGET(ctx->about_load_row));
    adw_preferences_page_add(about_page, hw_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(about_page), "about");

    /* 13. Session & Power */
    AdwPreferencesPage *power_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *power_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(power_grp, "Session Actions");
    const struct {
        const char *label;
        const char *action;
        gboolean destructive;
    } power_items[] = {
        {"Lock Screen", "lock", FALSE},
        {"Change Session", "session", FALSE},
        {"Restart", "reboot", FALSE},
        {"Shut Down", "poweroff", TRUE},
    };
    for (guint i = 0; i < G_N_ELEMENTS(power_items); i++) {
        AdwActionRow *row = ADW_ACTION_ROW(adw_action_row_new());
        adw_preferences_row_set_title(ADW_PREFERENCES_ROW(row), power_items[i].label);
        gtk_list_box_row_set_activatable(GTK_LIST_BOX_ROW(row), TRUE);
        adw_action_row_add_suffix(row, arcade_system_icon("chevron-right", 14));
        if (power_items[i].destructive) gtk_widget_add_css_class(GTK_WIDGET(row), "error");
        g_object_set_data(G_OBJECT(row), "power-action", (gpointer)power_items[i].action);
        g_signal_connect(row, "activated", G_CALLBACK(on_power_row_activated), ctx);
        adw_preferences_group_add(power_grp, GTK_WIDGET(row));
    }
    adw_preferences_page_add(power_page, power_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(power_page), "power");
}

static void init_theme_before_ui(AppCtx *ctx) {
    gboolean dark = FALSE;
    g_autofree char *theme_file = g_build_filename(g_get_user_config_dir(), "arcade-candy", "theme", NULL);
    g_autofree char *contents = NULL;
    if (g_file_get_contents(theme_file, &contents, NULL, NULL) && contents) {
        g_auto(GStrv) parts = g_strsplit(g_strstrip(contents), "|", -1);
        if (parts && parts[0] && parts[1]) {
            if (g_str_has_prefix(parts[1], "1")) dark = TRUE;
        }
    } else {
        g_autoptr(GSettings) iface = g_settings_new("org.gnome.desktop.interface");
        if (iface) {
            g_autofree char *scheme = g_settings_get_string(iface, "color-scheme");
            if (scheme && g_str_has_suffix(scheme, "dark")) dark = TRUE;
        }
    }
    ctx->is_dark = dark;
    adw_style_manager_set_color_scheme(
        adw_style_manager_get_default(),
        dark ? ADW_COLOR_SCHEME_FORCE_DARK : ADW_COLOR_SCHEME_FORCE_LIGHT);
}

static void on_activate(GtkApplication *app, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->win) {
        gtk_window_present(GTK_WINDOW(ctx->win));
        return;
    }

    init_theme_before_ui(ctx);

    g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
    gtk_css_provider_load_from_string(
        css,
        ".accent-dot { min-width: 24px; min-height: 24px; padding: 0; border-radius: 999px; }\n"
        ".accent-dot.selected { outline: 2px solid @accent_color; outline-offset: 2px; }\n"
        ".wallpaper-card { border-radius: 10px; padding: 3px; }\n"
        ".wallpaper-card.selected { outline: 2px solid @accent_color; }\n");
    gtk_style_context_add_provider_for_display(
        gdk_display_get_default(), GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

    ctx->win = ADW_APPLICATION_WINDOW(adw_application_window_new(app));
    gtk_window_set_title(GTK_WINDOW(ctx->win), "System Settings");
    gtk_window_set_default_size(GTK_WINDOW(ctx->win), 960, 650);
    gtk_widget_set_size_request(GTK_WIDGET(ctx->win), 700, 480);

    AdwNavigationSplitView *split = ADW_NAVIGATION_SPLIT_VIEW(adw_navigation_split_view_new());
    adw_navigation_split_view_set_min_sidebar_width(split, 220);
    adw_navigation_split_view_set_max_sidebar_width(split, 260);
    adw_navigation_split_view_set_sidebar_width_fraction(split, 0.25);

    /* Sidebar */
    AdwToolbarView *sb_toolbar = ADW_TOOLBAR_VIEW(adw_toolbar_view_new());
    AdwHeaderBar *sb_header = ADW_HEADER_BAR(adw_header_bar_new());
    adw_header_bar_set_show_end_title_buttons(sb_header, FALSE);
    GtkToggleButton *search_btn = GTK_TOGGLE_BUTTON(gtk_toggle_button_new());
    gtk_button_set_child(GTK_BUTTON(search_btn), arcade_system_icon("search", 16));
    gtk_widget_set_tooltip_text(GTK_WIDGET(search_btn), "Search");
    adw_header_bar_pack_start(sb_header, GTK_WIDGET(search_btn));
    adw_toolbar_view_add_top_bar(sb_toolbar, GTK_WIDGET(sb_header));

    GtkSearchBar *search_bar = GTK_SEARCH_BAR(gtk_search_bar_new());
    GtkSearchEntry *search_entry = GTK_SEARCH_ENTRY(gtk_search_entry_new());
    gtk_search_bar_set_child(search_bar, GTK_WIDGET(search_entry));
    gtk_search_bar_connect_entry(search_bar, GTK_EDITABLE(search_entry));
    g_object_bind_property(search_btn, "active", search_bar, "search-mode-enabled",
                           G_BINDING_BIDIRECTIONAL);
    g_signal_connect(search_entry, "search-changed", G_CALLBACK(on_search_changed), ctx);
    adw_toolbar_view_add_top_bar(sb_toolbar, GTK_WIDGET(search_bar));

    ctx->sidebar_list = GTK_LIST_BOX(gtk_list_box_new());
    gtk_widget_add_css_class(GTK_WIDGET(ctx->sidebar_list), "navigation-sidebar");
    gtk_list_box_set_selection_mode(ctx->sidebar_list, GTK_SELECTION_SINGLE);
    gtk_list_box_set_header_func(ctx->sidebar_list, sidebar_header_func, ctx, NULL);
    g_signal_connect(ctx->sidebar_list, "row-selected", G_CALLBACK(on_sidebar_row_selected), ctx);

    for (guint i = 0; i < G_N_ELEMENTS(PAGES); i++) {
        GtkListBoxRow *row = GTK_LIST_BOX_ROW(gtk_list_box_row_new());
        g_object_set_data(G_OBJECT(row), "page-id", (gpointer)PAGES[i].id);
        g_object_set_data(G_OBJECT(row), "page-label", (gpointer)PAGES[i].label);
        if (PAGES[i].section) {
            g_object_set_data(G_OBJECT(row), "page-sec", (gpointer)PAGES[i].section);
            g_object_set_data_full(G_OBJECT(row), "page-sec-lc",
                                   g_utf8_strdown(PAGES[i].section, -1), g_free);
        }
        g_object_set_data_full(G_OBJECT(row), "page-label-lc",
                               g_utf8_strdown(PAGES[i].label, -1), g_free);

        GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
        gtk_widget_set_margin_top(box, 6);
        gtk_widget_set_margin_bottom(box, 6);
        gtk_widget_set_margin_start(box, 8);
        gtk_widget_set_margin_end(box, 8);
        gtk_box_append(GTK_BOX(box), arcade_system_icon(PAGES[i].icon, 16));
        GtkWidget *lbl = gtk_label_new(PAGES[i].label);
        gtk_label_set_xalign(GTK_LABEL(lbl), 0.0f);
        gtk_box_append(GTK_BOX(box), lbl);
        gtk_list_box_row_set_child(row, box);
        gtk_list_box_append(ctx->sidebar_list, GTK_WIDGET(row));
        ctx->page_rows[i] = row;
    }

    GtkScrolledWindow *sb_scroll = GTK_SCROLLED_WINDOW(gtk_scrolled_window_new());
    gtk_scrolled_window_set_policy(sb_scroll, GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_scrolled_window_set_child(sb_scroll, GTK_WIDGET(ctx->sidebar_list));
    adw_toolbar_view_set_content(sb_toolbar, GTK_WIDGET(sb_scroll));
    adw_navigation_split_view_set_sidebar(split, adw_navigation_page_new(GTK_WIDGET(sb_toolbar), "Settings"));

    /* Content */
    AdwToolbarView *ct_toolbar = ADW_TOOLBAR_VIEW(adw_toolbar_view_new());
    AdwHeaderBar *ct_header = ADW_HEADER_BAR(adw_header_bar_new());
    ctx->content_title = ADW_WINDOW_TITLE(adw_window_title_new("Quick Settings", ""));
    adw_header_bar_set_title_widget(ct_header, GTK_WIDGET(ctx->content_title));
    adw_toolbar_view_add_top_bar(ct_toolbar, GTK_WIDGET(ct_header));

    ctx->stack = GTK_STACK(gtk_stack_new());
    gtk_stack_set_transition_type(ctx->stack, GTK_STACK_TRANSITION_TYPE_CROSSFADE);
    gtk_stack_set_transition_duration(ctx->stack, 120);
    build_pages(ctx);
    adw_toolbar_view_set_content(ct_toolbar, GTK_WIDGET(ctx->stack));

    ctx->content_page = adw_navigation_page_new(GTK_WIDGET(ct_toolbar), "Quick Settings");
    adw_navigation_split_view_set_content(split, ctx->content_page);
    adw_application_window_set_content(ctx->win, GTK_WIDGET(split));

    navigate_to(ctx, (ctx->initial_page && ctx->initial_page[0]) ? ctx->initial_page : "quick");
    probe_local_hardware(ctx);
    probe_wayfire_ini(ctx);
    probe_displays(ctx);
    apply_state(ctx);
    gtk_window_present(GTK_WINDOW(ctx->win));

    fetch_state_async(ctx);
    g_timeout_add(1500, on_poll_timer, ctx);
}

static int on_command_line(GApplication *app, GApplicationCommandLine *cmdline, gpointer user_data) {
    AppCtx *ctx = user_data;
    int argc = 0;
    g_auto(GStrv) argv = g_application_command_line_get_arguments(cmdline, &argc);
    const char *req_page = NULL;
    for (int i = 1; i < argc; i++) {
        if ((g_strcmp0(argv[i], "--page") == 0 || g_strcmp0(argv[i], "-p") == 0) && i + 1 < argc) {
            req_page = argv[++i];
        } else if (argv[i][0] != '-') {
            req_page = argv[i];
        }
    }
    if (req_page && req_page[0]) {
        set_str(&ctx->initial_page, req_page);
    }
    g_application_activate(app);
    if (ctx->win && req_page && req_page[0]) {
        navigate_to(ctx, req_page);
    }
    return 0;
}

int main(int argc, char **argv) {
    AppCtx ctx = {0};
    ctx.is_dark = TRUE;
    ctx.dynamic_theme = TRUE;
    ctx.custom_hue = 38;
    ctx.wobbly_spring = 8.0;
    ctx.wobbly_friction = 3.0;
    ctx.active_wallpaper = g_strdup("");
    ctx.active_lock_wallpaper = g_strdup("unsplash");
    ctx.wallpaper_target = g_strdup("desktop");
    ctx.dock_align = g_strdup("center");
    ctx.dock_width_mode = g_strdup("fit");
    ctx.dock_visibility = g_strdup("dodge");
    ctx.dock_translucent = TRUE;
    ctx.dock_magnify = TRUE;
    ctx.dock_icon_size = 48;
    ctx.anim_scale = 0.25;
    ctx.desktop_icon_size = g_strdup("medium");
    ctx.desktop_sort = g_strdup("name");
    ctx.natural_scroll = TRUE;
    ctx.tap_to_click = TRUE;
    ctx.kb_layout = g_strdup("us");
    ctx.wobbly_windows = TRUE;
    ctx.min_anim = g_strdup("squeezimize");
    ctx.open_anim = g_strdup("zoom");
    ctx.cursor_size = 24;
    ctx.current_user = g_strdup(g_get_user_name());
    ctx.cpu_text = g_strdup("0%");
    ctx.ram_text = g_strdup("0%");
    ctx.brightness_pct = 100;
    ctx.wifi_enabled = TRUE;
    ctx.system_kernel = g_strdup("Linux");
    ctx.system_cpu = g_strdup("x86_64");
    ctx.mem_total_str = g_strdup("Unknown");
    ctx.dmi_vendor = g_strdup("PC");
    ctx.dmi_product = g_strdup("Workstation");
    ctx.gpu_name = g_strdup("Integrated / Wayland GPU");
    ctx.display_output = g_strdup("");
    ctx.wallpapers = g_ptr_array_new_with_free_func(g_free);
    ctx.wifi_ssids = g_ptr_array_new_with_free_func(g_free);
    ctx.wifi_active = g_array_new(FALSE, FALSE, sizeof(gboolean));
    ctx.wifi_net_rows = g_ptr_array_new();
    ctx.user_rows = g_ptr_array_new();
    ctx.display_modes = g_ptr_array_new_with_free_func(g_free);

    g_autoptr(AdwApplication) app = adw_application_new("org.arcadecandy.Settings", G_APPLICATION_HANDLES_COMMAND_LINE);
    g_signal_connect(app, "activate", G_CALLBACK(on_activate), &ctx);
    g_signal_connect(app, "command-line", G_CALLBACK(on_command_line), &ctx);
    return g_application_run(G_APPLICATION(app), argc, argv);
}
