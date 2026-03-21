/*
 * gpod_shim.c — thin C wrapper over libgpod exposing a flat, ctypes-friendly API.
 *
 * Compiled at Docker build time:
 *   gcc -shared -fPIC -o gpod_shim.so gpod_shim.c \
 *       $(pkg-config --cflags --libs libgpod-1.0 glib-2.0)
 *
 * Implements the subset of libgpod used by ipod.py / gpod_ctypes.py.
 */

#include <gpod/itdb.h>
#include <glib.h>
#include <string.h>

/* ── Database ──────────────────────────────────────────────────────────────── */

void* gpod_db_open(const char *mountpoint) {
    GError *err = NULL;
    Itdb_iTunesDB *db = itdb_parse(mountpoint, &err);
    if (err) { g_error_free(err); return NULL; }
    return (void*)db;
}

void gpod_db_close(void *db) {
    if (db) itdb_free((Itdb_iTunesDB*)db);
}

int gpod_db_write(void *db) {
    GError *err = NULL;
    gboolean ok = itdb_write((Itdb_iTunesDB*)db, &err);
    if (err) { g_error_free(err); }
    return ok ? 1 : 0;
}

int gpod_db_track_count(void *db) {
    return (int)g_list_length(((Itdb_iTunesDB*)db)->tracks);
}

void* gpod_db_get_track(void *db, int index) {
    return g_list_nth_data(((Itdb_iTunesDB*)db)->tracks, (guint)index);
}

void gpod_db_add_track(void *db, void *track) {
    Itdb_iTunesDB *itdb = (Itdb_iTunesDB*)db;
    itdb_track_add(itdb, (Itdb_Track*)track, -1);
    /* Also register in the master playlist so the iPod can see it */
    Itdb_Playlist *mpl = itdb_playlist_mpl(itdb);
    if (mpl) itdb_playlist_add_track(mpl, (Itdb_Track*)track, -1);
}

int gpod_db_copy_track(void *db, void *track, const char *src_path) {
    GError *err = NULL;
    gboolean ok = itdb_cp_track_to_ipod((Itdb_Track*)track, src_path, &err);
    if (err) { g_error_free(err); }
    return ok ? 1 : 0;
}

void gpod_db_remove_track(void *db, void *track) {
    Itdb_iTunesDB *itdb = (Itdb_iTunesDB*)db;
    Itdb_Track *t = (Itdb_Track*)track;
    /* Remove from every playlist before unlinking from the main list */
    GList *pl = itdb->playlists;
    while (pl) {
        itdb_playlist_remove_track((Itdb_Playlist*)pl->data, t);
        pl = pl->next;
    }
    itdb_track_unlink(t);
    itdb_track_free(t);
}

int gpod_db_playlist_count(void *db) {
    return (int)g_list_length(((Itdb_iTunesDB*)db)->playlists);
}

void* gpod_db_get_playlist(void *db, int index) {
    return g_list_nth_data(((Itdb_iTunesDB*)db)->playlists, (guint)index);
}

void gpod_db_add_playlist(void *db, void *pl) {
    itdb_playlist_add((Itdb_iTunesDB*)db, (Itdb_Playlist*)pl, -1);
}

void gpod_db_remove_playlist(void *db, void *pl) {
    itdb_playlist_remove((Itdb_Playlist*)pl);
}

/* ── Track ─────────────────────────────────────────────────────────────────── */

void* gpod_track_new(void) {
    return (void*)itdb_track_new();
}

void gpod_track_free(void *track) {
    itdb_track_free((Itdb_Track*)track);
}

/* String getters */
const char* gpod_track_get_title(void *t)     { return ((Itdb_Track*)t)->title; }
const char* gpod_track_get_artist(void *t)    { return ((Itdb_Track*)t)->artist; }
const char* gpod_track_get_album(void *t)     { return ((Itdb_Track*)t)->album; }
const char* gpod_track_get_ipod_path(void *t) { return ((Itdb_Track*)t)->ipod_path; }

/* String setters — free old value, strdup new one via GLib */
static void _set_gstr(gchar **field, const char *val) {
    g_free(*field);
    *field = val ? g_strdup(val) : NULL;
}
void gpod_track_set_title(void *t, const char *v)  { _set_gstr(&((Itdb_Track*)t)->title,  v); }
void gpod_track_set_artist(void *t, const char *v) { _set_gstr(&((Itdb_Track*)t)->artist, v); }
void gpod_track_set_album(void *t, const char *v)  { _set_gstr(&((Itdb_Track*)t)->album,  v); }

/* Integer getters/setters */
int  gpod_track_get_track_nr(void *t)         { return (int)((Itdb_Track*)t)->track_nr; }
void gpod_track_set_track_nr(void *t, int v)  { ((Itdb_Track*)t)->track_nr = (gint32)v; }

/* ── Playlist ───────────────────────────────────────────────────────────────── */

void* gpod_playlist_new(const char *name) {
    return (void*)itdb_playlist_new(name, FALSE);
}

const char* gpod_playlist_get_name(void *pl) {
    return ((Itdb_Playlist*)pl)->name;
}

int gpod_playlist_track_count(void *pl) {
    return (int)g_list_length(((Itdb_Playlist*)pl)->members);
}

int gpod_playlist_is_master(void *pl) {
    return itdb_playlist_is_mpl((Itdb_Playlist*)pl) ? 1 : 0;
}

void gpod_playlist_add_track(void *pl, void *track) {
    itdb_playlist_add_track((Itdb_Playlist*)pl, (Itdb_Track*)track, -1);
}

void* gpod_playlist_get_track(void *pl, int index) {
    return g_list_nth_data(((Itdb_Playlist*)pl)->members, (guint)index);
}
