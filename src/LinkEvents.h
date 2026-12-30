#ifndef VIBE_LINK_EVENTS_H
#define VIBE_LINK_EVENTS_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>

// Empirical event sequences from this AU05 receiver, not a general HID protocol.
// Only inspect the report id and 2-byte event prefixes. Never use the periodic
// heartbeat, report volume or USB power as evidence of a wireless connection.
enum Link { UNKNOWN, LINK_DOWN, LINK_UP };
typedef struct {
    double down_start, up_start, sync_start;
    unsigned pairs, down_stage, up_stage, sync_stage, tail;
    int sync_after_up;
    enum Link last;
} Decoder;

static inline enum Link decode(Decoder *s, const uint8_t *data, size_t len, double now) {
    if (len != 64 || data[0] != 0x55) return UNKNOWN;
    uint16_t tag = (uint16_t)data[1] << 8 | data[2];
    if (now - s->down_start > 5.0) s->pairs = s->down_stage = 0;
    if (now - s->up_start > 3.0) s->up_stage = 0;
    if (now - s->sync_start > 3.0) s->sync_stage = 0;
    if (s->up_stage != 2 && s->sync_stage != 2) s->tail = 0;
    enum Link event = UNKNOWN;
    switch (tag) {
        case 0x4308:
            if (!s->pairs) s->down_start = now;
            s->down_stage = 1;
            break;
        case 0x7929:
            if (s->down_stage) s->pairs++;
            s->down_stage = 0;
            break;
        case 0x712f:
            if (s->pairs >= 2) event = LINK_DOWN;
            s->pairs = s->down_stage = 0;
            break;
        case 0x54c1:
            if (!s->up_stage) {
                s->up_start = now;
                s->up_stage = 1;
            }
            break;
        case 0xce68:
            if (s->up_stage == 1) s->up_stage = 2;
            break;
        // On startup we observed three ordered pairs interspersed with
        // variable updates. Require two pairs in order within 3 seconds.
        case 0xcdf7:
            if (!s->sync_stage) {
                s->sync_start = now;
                s->sync_after_up = s->up_stage == 2;
                s->sync_stage = 1;
            }
            break;
        case 0xd6bb:
            if (s->sync_stage == 1) {
                s->sync_stage = 2;
                if (s->up_stage == 2 && s->sync_after_up && s->sync_start >= s->up_start)
                    event = LINK_UP;
            }
            break;
        case 0xee9d:
            s->tail = (s->up_stage == 2 || s->sync_stage == 2);
            break;
        case 0xcf94:
            if (s->tail) event = LINK_UP;
            break;
    }
    if (!event) return UNKNOWN;
    s->pairs = s->down_stage = s->up_stage = s->sync_stage = s->tail = 0;
    if (s->last == event) return UNKNOWN;
    s->last = event;
    return event;
}
#endif
