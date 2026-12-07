#include <adwaita.h>
#include <gtk/gtk.h>

static void init_theme_before_ui(void) {
    gboolean dark = FALSE;
    g_autofree char *theme_file = g_build_filename(g_get_user_config_dir(), "arcade-candy", "theme", NULL);
    g_autofree char *contents = NULL;
    if (g_file_get_contents(theme_file, &contents, NULL, NULL) && contents) {
        g_auto(GStrv) parts = g_strsplit(g_strstrip(contents), "|", -1);
        if (parts && parts[0] && parts[1] && g_str_has_prefix(parts[1], "1"))
            dark = TRUE;
    } else {
        g_autoptr(GSettings) iface = g_settings_new("org.gnome.desktop.interface");
        if (iface) {
            g_autofree char *scheme = g_settings_get_string(iface, "color-scheme");
            if (scheme && g_str_has_suffix(scheme, "dark"))
                dark = TRUE;
        }
    }
    adw_style_manager_set_color_scheme(
        adw_style_manager_get_default(),
        dark ? ADW_COLOR_SCHEME_FORCE_DARK : ADW_COLOR_SCHEME_FORCE_LIGHT);
}

static void on_activate(GtkApplication *app, gpointer user_data) {
    (void)user_data;
    init_theme_before_ui();

    AdwApplicationWindow *win = ADW_APPLICATION_WINDOW(adw_application_window_new(app));
    gtk_window_set_title(GTK_WINDOW(win), "Arcade Connect");
    gtk_window_set_default_size(GTK_WINDOW(win), 820, 560);
    gtk_widget_set_size_request(GTK_WIDGET(win), 600, 420);

    AdwToolbarView *toolbar = ADW_TOOLBAR_VIEW(adw_toolbar_view_new());
    AdwHeaderBar *header = ADW_HEADER_BAR(adw_header_bar_new());
    adw_toolbar_view_add_top_bar(toolbar, GTK_WIDGET(header));

    AdwStatusPage *status = ADW_STATUS_PAGE(adw_status_page_new());
    adw_status_page_set_title(status, "Arcade Connect");
    adw_status_page_set_description(
        status,
        "Pair nearby devices to share files, sync clipboard, and mirror notifications.");
    adw_status_page_set_icon_name(status, "network-wireless-symbolic");

    adw_toolbar_view_set_content(toolbar, GTK_WIDGET(status));
    adw_application_window_set_content(win, GTK_WIDGET(toolbar));
    gtk_window_present(GTK_WINDOW(win));
}

int main(int argc, char **argv) {
    g_autoptr(AdwApplication) app = adw_application_new(
        "org.arcade.Connect", G_APPLICATION_DEFAULT_FLAGS);
    g_signal_connect(app, "activate", G_CALLBACK(on_activate), NULL);
    return g_application_run(G_APPLICATION(app), argc, argv);
}
