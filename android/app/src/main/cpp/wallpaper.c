#include "renderer.c"
API void render_mobile(uint8_t *out, int theme) {
    if (out && theme >= 1 && theme <= 5) wallpaper(out, 800, 450, theme);
}
