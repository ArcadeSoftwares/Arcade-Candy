#include <adwaita.h>
#include <gtk/gtk.h>
#include <json-glib/json-glib.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define IPC_TARGET "/etc/arcade-candy/desktop/shell.qml"

typedef struct {
    const char *id;
    const char *label;
    const char *icon;
    const char *section;
} PageDef;

static const PageDef PAGES[] = {
    {"wifi", "Wi-Fi", "network-wireless-symbolic", "Connectivity"},
    {"bluetooth", "Bluetooth", "bluetooth-active-symbolic", "Connectivity"},
    {"appearance", "Appearance", "preferences-desktop-appearance-symbolic", "Personalization"},
    {"wallpaper", "Wallpaper", "preferences-desktop-wallpaper-symbolic", "Personalization"},
    {"dock", "Desktop & Dock", "view-grid-symbolic", "Personalization"},
    {"sound", "Sound", "audio-volume-high-symbolic", "Hardware"},
    {"displays", "Displays", "video-display-symbolic", "Hardware"},
    {"input", "Keyboard & Mouse", "input-mouse-symbolic", "Hardware"},
    {"lockscreen", "Lock Screen", "system-lock-screen-symbolic", "System"},
    {"datetime", "Date & Time", "preferences-system-time-symbolic", "System"},
    {"about", "General & About", "help-about-symbolic", "System"},
    {"power", "Session & Power", "system-shutdown-symbolic", "System"},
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

static const int BRIGHTNESS_LEVELS[] = {25, 50, 75, 100};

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

    /* Live state */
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
    char *current_user;
    char *cpu_text;
    char *ram_text;
    int brightness_pct;
    gboolean wifi_enabled;
    gboolean bt_powered;
    char *system_kernel;
    char *system_cpu;

    GPtrArray *wallpapers;   /* array of char* */
    GPtrArray *wifi_ssids;   /* array of char* */
    GArray *wifi_active;     /* array of gboolean */

    char *wallpapers_sig;
    char *wifi_sig;
    gboolean syncing;
    gboolean poll_in_flight;

    /* Widgets */
    AdwSwitchRow *wifi_sw;
    AdwPreferencesGroup *wifi_net_group;
    GPtrArray *wifi_net_rows;

    AdwSwitchRow *bt_sw;

    GtkToggleButton *btn_light;
    GtkToggleButton *btn_dark;
    GtkToggleButton *btn_custom;
    GtkButton *accent_btns[G_N_ELEMENTS(ACCENTS)];

    GtkToggleButton *wp_btn_desktop;
    GtkToggleButton *wp_btn_lock;
    GtkFlowBox *wp_flow;

    GtkToggleButton *vis_btns[G_N_ELEMENTS(VIS_OPTIONS)];
    AdwSwitchRow *dock_merged_sw;
    AdwSwitchRow *dock_glass_sw;
    AdwSwitchRow *dock_mag_sw;
    AdwActionRow *dock_size_row;

    AdwActionRow *bright_row;
    GtkToggleButton *bright_btns[G_N_ELEMENTS(BRIGHTNESS_LEVELS)];

    AdwSwitchRow *nat_scroll_sw;
    AdwSwitchRow *tap_click_sw;
    AdwSwitchRow *clock_24_sw;
    AdwActionRow *lock_row;

    AdwActionRow *about_user_row;
    AdwActionRow *about_kernel_row;
    AdwActionRow *about_cpu_row;
    AdwActionRow *about_load_row;
} AppCtx;

static void spawn_argv(const char *const *argv) {
    GError *err = NULL;
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_NONE, &err);
    if (!proc && err) {
        g_clear_error(&err);
    }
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
    for (int j = 0; j < nargs && i < 15; j++) {
        argv[i++] = args[j];
    }
    argv[i] = NULL;
    spawn_argv(argv);
}

static void set_str(char **dst, const char *val) {
    g_free(*dst);
    *dst = g_strdup(val ? val : "");
}

static void apply_state(AppCtx *ctx);
static void refresh_wallpapers(AppCtx *ctx);
static void refresh_wifi_networks(AppCtx *ctx);

static void push_theme(AppCtx *ctx, gboolean dark, gboolean dynamic, int hue) {
    ctx->is_dark = dark;
    ctx->dynamic_theme = dynamic;
    ctx->custom_hue = hue;
    apply_state(ctx);

    char hue_buf[16];
    g_snprintf(hue_buf, sizeof(hue_buf), "%d", hue);
    const char *args[] = {"setTheme", dark ? "true" : "false", dynamic ? "true" : "false", hue_buf};
    qs_call(args, 4);
}

static void push_wallpaper(AppCtx *ctx, const char *target, const char *path) {
    set_str(&ctx->wallpaper_target, target);
    if (g_strcmp0(target, "lockscreen") == 0) {
        set_str(&ctx->active_lock_wallpaper, path);
    } else {
        ctx->has_custom_wallpaper = g_strcmp0(path, "auto") != 0;
        if (ctx->has_custom_wallpaper) {
            set_str(&ctx->active_wallpaper, path);
        }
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

    for (GtkWidget *w = gtk_widget_get_first_child(GTK_WIDGET(ctx->sidebar_list));
         w != NULL;
         w = gtk_widget_get_next_sibling(w)) {
        const char *pid = g_object_get_data(G_OBJECT(w), "page-id");
        if (!pid) {
            gtk_widget_set_visible(w, !has_q);
            continue;
        }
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

static void on_wifi_toggled(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    gboolean active = adw_switch_row_get_active(ADW_SWITCH_ROW(obj));
    const char *argv[] = {"nmcli", "radio", "wifi", active ? "on" : "off", NULL};
    spawn_argv(argv);
}

static void on_bt_toggled(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    gboolean active = adw_switch_row_get_active(ADW_SWITCH_ROW(obj));
    const char *argv[] = {"bluetoothctl", "power", active ? "on" : "off", NULL};
    spawn_argv(argv);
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

static void on_dock_size_step(GtkButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    int delta = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(b), "delta"));
    int nxt = ctx->dock_icon_size + delta;
    if (nxt < 36) nxt = 36;
    if (nxt > 68) nxt = 68;
    ctx->dock_icon_size = nxt;
    char title[48];
    g_snprintf(title, sizeof(title), "Icon Size (%d px)", nxt);
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_size_row), title);
    push_dock(ctx);
}

static void on_vol_down(GtkButton *b, gpointer user_data) {
    (void)b;
    (void)user_data;
    const char *argv[] = {"wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "10%-", NULL};
    spawn_argv(argv);
}

static void on_vol_up(GtkButton *b, gpointer user_data) {
    (void)b;
    (void)user_data;
    const char *argv[] = {"wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "10%+", NULL};
    spawn_argv(argv);
}

static void on_brightness(GtkToggleButton *b, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->syncing || !gtk_toggle_button_get_active(b)) return;
    int pct = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(b), "pct"));
    ctx->brightness_pct = pct;
    char sub[16];
    g_snprintf(sub, sizeof(sub), "%d%%", pct);
    adw_action_row_set_subtitle(ctx->bright_row, sub);
    const char *argv[] = {"brightnessctl", "set", sub, NULL};
    spawn_argv(argv);
}

static void on_behavior_sw(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)obj;
    (void)pspec;
    AppCtx *ctx = user_data;
    if (ctx->syncing) return;
    ctx->natural_scroll = adw_switch_row_get_active(ctx->nat_scroll_sw);
    ctx->tap_to_click = adw_switch_row_get_active(ctx->tap_click_sw);
    ctx->use_24h = adw_switch_row_get_active(ctx->clock_24_sw);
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
        adw_action_row_add_prefix(row, gtk_image_new_from_icon_name("network-wireless-signal-excellent-symbolic"));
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
    } else {
        gtk_toggle_button_set_active(ctx->btn_custom, TRUE);
    }

    for (guint i = 0; i < G_N_ELEMENTS(ACCENTS); i++) {
        if (!ctx->dynamic_theme && abs(ctx->custom_hue - ACCENTS[i].hue) < 10)
            gtk_widget_add_css_class(GTK_WIDGET(ctx->accent_btns[i]), "selected");
        else
            gtk_widget_remove_css_class(GTK_WIDGET(ctx->accent_btns[i]), "selected");
    }

    adw_switch_row_set_active(ctx->wifi_sw, ctx->wifi_enabled);
    adw_switch_row_set_active(ctx->bt_sw, ctx->bt_powered);

    for (guint i = 0; i < G_N_ELEMENTS(VIS_OPTIONS); i++) {
        if (g_strcmp0(ctx->dock_visibility, VIS_OPTIONS[i].id) == 0)
            gtk_toggle_button_set_active(ctx->vis_btns[i], TRUE);
    }
    adw_switch_row_set_active(ctx->dock_merged_sw, !ctx->dock_floating);
    adw_switch_row_set_active(ctx->dock_glass_sw, ctx->dock_translucent);
    adw_switch_row_set_active(ctx->dock_mag_sw, ctx->dock_magnify);

    char size_title[48];
    g_snprintf(size_title, sizeof(size_title), "Icon Size (%d px)", ctx->dock_icon_size);
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->dock_size_row), size_title);

    char bsub[16];
    g_snprintf(bsub, sizeof(bsub), "%d%%", ctx->brightness_pct);
    adw_action_row_set_subtitle(ctx->bright_row, bsub);
    for (guint i = 0; i < G_N_ELEMENTS(BRIGHTNESS_LEVELS); i++) {
        if (abs(ctx->brightness_pct - BRIGHTNESS_LEVELS[i]) < 12)
            gtk_toggle_button_set_active(ctx->bright_btns[i], TRUE);
    }

    adw_switch_row_set_active(ctx->nat_scroll_sw, ctx->natural_scroll);
    adw_switch_row_set_active(ctx->tap_click_sw, ctx->tap_to_click);
    adw_switch_row_set_active(ctx->clock_24_sw, ctx->use_24h);

    adw_action_row_set_subtitle(
        ctx->lock_row,
        g_strcmp0(ctx->active_lock_wallpaper, "unsplash") == 0 ? "Unsplash Default" : "Custom");

    adw_action_row_set_subtitle(ctx->about_user_row, ctx->current_user);
    adw_action_row_set_subtitle(ctx->about_kernel_row, ctx->system_kernel);
    adw_action_row_set_subtitle(ctx->about_cpu_row, ctx->system_cpu);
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
    ctx->anim_scale = json_dbl(o, "animScale", 1.0);
    ctx->use_24h = json_bool(o, "use24HourClock", FALSE);
    set_str(&ctx->desktop_icon_size, json_str(o, "desktopIconSizeMode", "medium"));
    set_str(&ctx->desktop_sort, json_str(o, "desktopSortMode", "name"));
    ctx->natural_scroll = json_bool(o, "naturalScroll", TRUE);
    ctx->tap_to_click = json_bool(o, "tapToClick", TRUE);
    set_str(&ctx->kb_layout, json_str(o, "kbLayout", "us"));
    ctx->wobbly_windows = json_bool(o, "wobblyWindows", TRUE);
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
    g_autoptr(GError) err = NULL;
    g_autoptr(GSubprocess) proc = g_subprocess_newv(argv, G_SUBPROCESS_FLAGS_STDOUT_PIPE | G_SUBPROCESS_FLAGS_STDERR_SILENCE, &err);
    if (!proc) {
        ctx->poll_in_flight = FALSE;
        return;
    }
    g_subprocess_communicate_utf8_async(proc, NULL, NULL, on_ipc_finished, ctx);
}

static gboolean on_poll_timer(gpointer user_data) {
    AppCtx *ctx = user_data;
    if (gtk_widget_get_visible(GTK_WIDGET(ctx->win))) {
        fetch_state_async(ctx);
    }
    return G_SOURCE_CONTINUE;
}

/* --- UI Construction --- */
static void build_pages(AppCtx *ctx) {
    /* 1. Wi-Fi */
    AdwPreferencesPage *wifi_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *wifi_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->wifi_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->wifi_sw), "Wi-Fi");
    g_signal_connect(ctx->wifi_sw, "notify::active", G_CALLBACK(on_wifi_toggled), ctx);
    adw_preferences_group_add(wifi_grp, GTK_WIDGET(ctx->wifi_sw));
    adw_preferences_page_add(wifi_page, wifi_grp);

    ctx->wifi_net_group = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(ctx->wifi_net_group, "Available Networks");
    adw_preferences_page_add(wifi_page, ctx->wifi_net_group);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(wifi_page), "wifi");

    /* 2. Bluetooth */
    AdwPreferencesPage *bt_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *bt_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->bt_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->bt_sw), "Bluetooth");
    g_signal_connect(ctx->bt_sw, "notify::active", G_CALLBACK(on_bt_toggled), ctx);
    adw_preferences_group_add(bt_grp, GTK_WIDGET(ctx->bt_sw));
    adw_preferences_page_add(bt_page, bt_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(bt_page), "bluetooth");

    /* 3. Appearance */
    AdwPreferencesPage *app_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *style_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(style_grp, "Style");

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

    /* 4. Wallpaper */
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

    /* 5. Desktop & Dock */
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
    GtkWidget *size_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(size_box, "linked");
    gtk_widget_set_valign(size_box, GTK_ALIGN_CENTER);
    GtkWidget *btn_dec = gtk_button_new_from_icon_name("list-remove-symbolic");
    GtkWidget *btn_inc = gtk_button_new_from_icon_name("list-add-symbolic");
    g_object_set_data(G_OBJECT(btn_dec), "delta", GINT_TO_POINTER(-4));
    g_object_set_data(G_OBJECT(btn_inc), "delta", GINT_TO_POINTER(4));
    g_signal_connect(btn_dec, "clicked", G_CALLBACK(on_dock_size_step), ctx);
    g_signal_connect(btn_inc, "clicked", G_CALLBACK(on_dock_size_step), ctx);
    gtk_box_append(GTK_BOX(size_box), btn_dec);
    gtk_box_append(GTK_BOX(size_box), btn_inc);
    adw_action_row_add_suffix(ctx->dock_size_row, size_box);
    adw_preferences_group_add(dock_grp, GTK_WIDGET(ctx->dock_size_row));
    adw_preferences_page_add(dock_page, dock_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(dock_page), "dock");

    /* 6. Sound */
    AdwPreferencesPage *sound_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *sound_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(sound_grp, "Output");
    AdwActionRow *vol_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(vol_row), "Output Volume");
    adw_action_row_set_subtitle(vol_row, "Adjust default audio sink");
    GtkWidget *vol_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(vol_box, "linked");
    gtk_widget_set_valign(vol_box, GTK_ALIGN_CENTER);
    GtkWidget *v_down = gtk_button_new_with_label("− 10%");
    GtkWidget *v_up = gtk_button_new_with_label("+ 10%");
    g_signal_connect(v_down, "clicked", G_CALLBACK(on_vol_down), ctx);
    g_signal_connect(v_up, "clicked", G_CALLBACK(on_vol_up), ctx);
    gtk_box_append(GTK_BOX(vol_box), v_down);
    gtk_box_append(GTK_BOX(vol_box), v_up);
    adw_action_row_add_suffix(vol_row, vol_box);
    adw_preferences_group_add(sound_grp, GTK_WIDGET(vol_row));
    adw_preferences_page_add(sound_page, sound_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(sound_page), "sound");

    /* 7. Displays */
    AdwPreferencesPage *disp_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *disp_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(disp_grp, "Brightness");
    ctx->bright_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->bright_row), "Screen Brightness");
    GtkWidget *bright_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(bright_box, "linked");
    gtk_widget_set_valign(bright_box, GTK_ALIGN_CENTER);
    for (guint i = 0; i < G_N_ELEMENTS(BRIGHTNESS_LEVELS); i++) {
        char lbl[16];
        g_snprintf(lbl, sizeof(lbl), "%d%%", BRIGHTNESS_LEVELS[i]);
        GtkToggleButton *b = GTK_TOGGLE_BUTTON(gtk_toggle_button_new_with_label(lbl));
        if (i > 0) gtk_toggle_button_set_group(b, ctx->bright_btns[0]);
        g_object_set_data(G_OBJECT(b), "pct", GINT_TO_POINTER(BRIGHTNESS_LEVELS[i]));
        g_signal_connect(b, "toggled", G_CALLBACK(on_brightness), ctx);
        gtk_box_append(GTK_BOX(bright_box), GTK_WIDGET(b));
        ctx->bright_btns[i] = b;
    }
    adw_action_row_add_suffix(ctx->bright_row, bright_box);
    adw_preferences_group_add(disp_grp, GTK_WIDGET(ctx->bright_row));
    adw_preferences_page_add(disp_page, disp_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(disp_page), "displays");

    /* 8. Keyboard & Mouse */
    AdwPreferencesPage *input_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *input_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(input_grp, "Touchpad & Mouse");
    ctx->nat_scroll_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->nat_scroll_sw), "Natural Scrolling");
    g_signal_connect(ctx->nat_scroll_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(input_grp, GTK_WIDGET(ctx->nat_scroll_sw));

    ctx->tap_click_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->tap_click_sw), "Tap to Click");
    g_signal_connect(ctx->tap_click_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(input_grp, GTK_WIDGET(ctx->tap_click_sw));
    adw_preferences_page_add(input_page, input_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(input_page), "input");

    /* 9. Lock Screen */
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

    /* 10. Date & Time */
    AdwPreferencesPage *dt_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *dt_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    ctx->clock_24_sw = ADW_SWITCH_ROW(adw_switch_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->clock_24_sw), "24-Hour Time");
    g_signal_connect(ctx->clock_24_sw, "notify::active", G_CALLBACK(on_behavior_sw), ctx);
    adw_preferences_group_add(dt_grp, GTK_WIDGET(ctx->clock_24_sw));
    adw_preferences_page_add(dt_page, dt_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(dt_page), "datetime");

    /* 11. General & About */
    AdwPreferencesPage *about_page = ADW_PREFERENCES_PAGE(adw_preferences_page_new());
    AdwPreferencesGroup *about_grp = ADW_PREFERENCES_GROUP(adw_preferences_group_new());
    adw_preferences_group_set_title(about_grp, "Arcade Linux — Arcade Candy Desktop");
    ctx->about_user_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_user_row), "User");
    ctx->about_kernel_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_kernel_row), "Kernel");
    ctx->about_cpu_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_cpu_row), "Chip / CPU");
    ctx->about_load_row = ADW_ACTION_ROW(adw_action_row_new());
    adw_preferences_row_set_title(ADW_PREFERENCES_ROW(ctx->about_load_row), "Live Load");
    adw_preferences_group_add(about_grp, GTK_WIDGET(ctx->about_user_row));
    adw_preferences_group_add(about_grp, GTK_WIDGET(ctx->about_kernel_row));
    adw_preferences_group_add(about_grp, GTK_WIDGET(ctx->about_cpu_row));
    adw_preferences_group_add(about_grp, GTK_WIDGET(ctx->about_load_row));
    adw_preferences_page_add(about_page, about_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(about_page), "about");

    /* 12. Session & Power */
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
        adw_action_row_add_suffix(row, gtk_image_new_from_icon_name("go-next-symbolic"));
        if (power_items[i].destructive) gtk_widget_add_css_class(GTK_WIDGET(row), "error");
        g_object_set_data(G_OBJECT(row), "power-action", (gpointer)power_items[i].action);
        g_signal_connect(row, "activated", G_CALLBACK(on_power_row_activated), ctx);
        adw_preferences_group_add(power_grp, GTK_WIDGET(row));
    }
    adw_preferences_page_add(power_page, power_grp);
    gtk_stack_add_named(ctx->stack, GTK_WIDGET(power_page), "power");
}

static void on_activate(GtkApplication *app, gpointer user_data) {
    AppCtx *ctx = user_data;
    if (ctx->win) {
        gtk_window_present(GTK_WINDOW(ctx->win));
        return;
    }

    g_autoptr(GtkCssProvider) css = gtk_css_provider_new();
    gtk_css_provider_load_from_string(
        css,
        ".accent-dot { min-width: 24px; min-height: 24px; padding: 0; border-radius: 999px; }\n"
        ".accent-dot.selected { outline: 2px solid @accent_color; outline-offset: 2px; }\n"
        ".wallpaper-card { border-radius: 10px; padding: 3px; }\n"
        ".wallpaper-card.selected { outline: 2px solid @accent_color; }\n"
        ".sidebar-sep { margin-top: 6px; margin-bottom: 6px; }\n");
    gtk_style_context_add_provider_for_display(
        gdk_display_get_default(), GTK_STYLE_PROVIDER(css), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

    ctx->win = ADW_APPLICATION_WINDOW(adw_application_window_new(app));
    gtk_window_set_title(GTK_WINDOW(ctx->win), "System Settings");
    gtk_window_set_default_size(GTK_WINDOW(ctx->win), 920, 620);
    gtk_widget_set_size_request(GTK_WIDGET(ctx->win), 680, 460);

    AdwNavigationSplitView *split = ADW_NAVIGATION_SPLIT_VIEW(adw_navigation_split_view_new());
    adw_navigation_split_view_set_min_sidebar_width(split, 210);
    adw_navigation_split_view_set_max_sidebar_width(split, 250);
    adw_navigation_split_view_set_sidebar_width_fraction(split, 0.26);

    /* Sidebar */
    AdwToolbarView *sb_toolbar = ADW_TOOLBAR_VIEW(adw_toolbar_view_new());
    AdwHeaderBar *sb_header = ADW_HEADER_BAR(adw_header_bar_new());
    adw_header_bar_set_show_end_title_buttons(sb_header, FALSE);
    GtkToggleButton *search_btn = GTK_TOGGLE_BUTTON(gtk_toggle_button_new());
    gtk_button_set_icon_name(GTK_BUTTON(search_btn), "system-search-symbolic");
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
    g_signal_connect(ctx->sidebar_list, "row-selected", G_CALLBACK(on_sidebar_row_selected), ctx);

    const char *prev_sec = NULL;
    GtkListBoxRow *default_row = NULL;
    for (guint i = 0; i < G_N_ELEMENTS(PAGES); i++) {
        if (prev_sec && g_strcmp0(PAGES[i].section, prev_sec) != 0) {
            GtkListBoxRow *sep_row = GTK_LIST_BOX_ROW(gtk_list_box_row_new());
            gtk_list_box_row_set_selectable(sep_row, FALSE);
            gtk_list_box_row_set_activatable(sep_row, FALSE);
            GtkWidget *sep = gtk_separator_new(GTK_ORIENTATION_HORIZONTAL);
            gtk_widget_add_css_class(sep, "sidebar-sep");
            gtk_list_box_row_set_child(sep_row, sep);
            gtk_list_box_append(ctx->sidebar_list, GTK_WIDGET(sep_row));
        }
        prev_sec = PAGES[i].section;

        GtkListBoxRow *row = GTK_LIST_BOX_ROW(gtk_list_box_row_new());
        g_object_set_data(G_OBJECT(row), "page-id", (gpointer)PAGES[i].id);
        g_object_set_data(G_OBJECT(row), "page-label", (gpointer)PAGES[i].label);
        g_object_set_data_full(G_OBJECT(row), "page-label-lc",
                               g_utf8_strdown(PAGES[i].label, -1), g_free);
        g_object_set_data_full(G_OBJECT(row), "page-sec-lc",
                               g_utf8_strdown(PAGES[i].section, -1), g_free);

        GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
        gtk_widget_set_margin_top(box, 7);
        gtk_widget_set_margin_bottom(box, 7);
        gtk_widget_set_margin_start(box, 8);
        gtk_widget_set_margin_end(box, 8);
        gtk_box_append(GTK_BOX(box), gtk_image_new_from_icon_name(PAGES[i].icon));
        GtkWidget *lbl = gtk_label_new(PAGES[i].label);
        gtk_label_set_xalign(GTK_LABEL(lbl), 0.0f);
        gtk_box_append(GTK_BOX(box), lbl);
        gtk_list_box_row_set_child(row, box);
        gtk_list_box_append(ctx->sidebar_list, GTK_WIDGET(row));

        if (g_strcmp0(PAGES[i].id, "appearance") == 0) default_row = row;
    }

    GtkScrolledWindow *sb_scroll = GTK_SCROLLED_WINDOW(gtk_scrolled_window_new());
    gtk_scrolled_window_set_policy(sb_scroll, GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_scrolled_window_set_child(sb_scroll, GTK_WIDGET(ctx->sidebar_list));
    adw_toolbar_view_set_content(sb_toolbar, GTK_WIDGET(sb_scroll));
    adw_navigation_split_view_set_sidebar(split, adw_navigation_page_new(GTK_WIDGET(sb_toolbar), "Settings"));

    /* Content */
    AdwToolbarView *ct_toolbar = ADW_TOOLBAR_VIEW(adw_toolbar_view_new());
    AdwHeaderBar *ct_header = ADW_HEADER_BAR(adw_header_bar_new());
    ctx->content_title = ADW_WINDOW_TITLE(adw_window_title_new("Appearance", ""));
    adw_header_bar_set_title_widget(ct_header, GTK_WIDGET(ctx->content_title));
    adw_toolbar_view_add_top_bar(ct_toolbar, GTK_WIDGET(ct_header));

    ctx->stack = GTK_STACK(gtk_stack_new());
    gtk_stack_set_transition_type(ctx->stack, GTK_STACK_TRANSITION_TYPE_CROSSFADE);
    gtk_stack_set_transition_duration(ctx->stack, 120);
    build_pages(ctx);
    adw_toolbar_view_set_content(ct_toolbar, GTK_WIDGET(ctx->stack));

    ctx->content_page = adw_navigation_page_new(GTK_WIDGET(ct_toolbar), "Appearance");
    adw_navigation_split_view_set_content(split, ctx->content_page);
    adw_application_window_set_content(ctx->win, GTK_WIDGET(split));

    if (default_row) gtk_list_box_select_row(ctx->sidebar_list, default_row);
    apply_state(ctx);
    gtk_window_present(GTK_WINDOW(ctx->win));

    fetch_state_async(ctx);
    g_timeout_add(1500, on_poll_timer, ctx);
}

int main(int argc, char **argv) {
    AppCtx ctx = {0};
    ctx.is_dark = TRUE;
    ctx.dynamic_theme = TRUE;
    ctx.custom_hue = 38;
    ctx.active_wallpaper = g_strdup("");
    ctx.active_lock_wallpaper = g_strdup("unsplash");
    ctx.wallpaper_target = g_strdup("desktop");
    ctx.dock_align = g_strdup("center");
    ctx.dock_width_mode = g_strdup("fit");
    ctx.dock_visibility = g_strdup("dodge");
    ctx.dock_translucent = TRUE;
    ctx.dock_magnify = TRUE;
    ctx.dock_icon_size = 48;
    ctx.anim_scale = 1.0;
    ctx.desktop_icon_size = g_strdup("medium");
    ctx.desktop_sort = g_strdup("name");
    ctx.natural_scroll = TRUE;
    ctx.tap_to_click = TRUE;
    ctx.kb_layout = g_strdup("us");
    ctx.wobbly_windows = TRUE;
    ctx.current_user = g_strdup(g_get_user_name());
    ctx.cpu_text = g_strdup("0%");
    ctx.ram_text = g_strdup("0%");
    ctx.brightness_pct = 100;
    ctx.wifi_enabled = TRUE;
    ctx.system_kernel = g_strdup("Linux");
    ctx.system_cpu = g_strdup("x86_64");
    ctx.wallpapers = g_ptr_array_new_with_free_func(g_free);
    ctx.wifi_ssids = g_ptr_array_new_with_free_func(g_free);
    ctx.wifi_active = g_array_new(FALSE, FALSE, sizeof(gboolean));
    ctx.wifi_net_rows = g_ptr_array_new();

    g_autoptr(AdwApplication) app = adw_application_new("org.arcadecandy.Settings", G_APPLICATION_DEFAULT_FLAGS);
    g_signal_connect(app, "activate", G_CALLBACK(on_activate), &ctx);
    return g_application_run(G_APPLICATION(app), argc, argv);
}
