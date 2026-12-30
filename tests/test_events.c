#include "LinkEvents.h"
#include <assert.h>
#include <stdio.h>
static enum Link input(Decoder *s, uint16_t tag, double now) {
    uint8_t data[64] = {0x55, tag >> 8, tag & 255};
    return decode(s, data, sizeof data, now);
}
static enum Link power_on(Decoder *s, double t) {
    assert(!input(s, 0x54c1, t) && !input(s, 0xce68, t+.16));
    assert(!input(s, 0x3534, t+.2) && !input(s, 0xcdf7, t+.58));
    return input(s, 0xd6bb, t+.6);
}
static enum Link power_off(Decoder *s, double t) {
    for (int i=0;i<5;i++) {
        assert(!input(s, 0x4308, t+.18*i));
        assert(!input(s, 0x7929, t+.18*i+.02));
        if (i==2) assert(!input(s, 0x2456, t+.5));
    }
    return input(s, 0x712f, t+2.26);
}
int main(void) {
    Decoder s = {0};
    uint8_t data[64] = {0x54,0x54,0xc1};
    assert(!decode(&s,data,64,0) && !s.up_stage);
    data[0]=0x55;
    assert(!decode(&s,data,63,0) && !s.up_stage);
    assert(!input(&s,0x712f,1) && !input(&s,0x2456,2));
    assert(!input(&s,0x54c1,3) && !input(&s,0xce68,9));
    assert(!input(&s,0x3534,9.1) && !input(&s,0xcdf7,9.2) && !input(&s,0xd6bb,9.3));
    assert(power_off(&s,10)==LINK_DOWN);
    assert(power_on(&s,14)==LINK_UP);
    assert(!power_on(&s,21));
    assert(!input(&s,0x4308,23) && !input(&s,0x7929,23.1) && !input(&s,0x712f,24));
    assert(power_off(&s,29)==LINK_DOWN);
    assert(!power_off(&s,34));
    // Replay just the event types from the two observed AU05 startups.
    for (int i=0; i<2; ++i) {
        Decoder replay = {0};
        uint16_t tags[] = {0x54c1,0xce68,i ? 0x3f66 : 0x3534,0x50e1,0xcdf7,0xcdf7,0xd6bb,0xd6bb,0xd6bb,0x1793};
        for (int k=0; k<10; ++k)
            assert(input(&replay,tags[k],k*.1)==(k == 6 ? LINK_UP : UNKNOWN));
    }
    Decoder partial = {0};
    assert(!input(&partial,0x54c1,1) && !input(&partial,0xce68,1.1));
    assert(!input(&partial,0xd6bb,1.2) && !input(&partial,0xcdf7,1.3));
    assert(!input(&partial,0xd6bb,5));
    Decoder missing = {0};
    assert(!input(&missing,0xcdf7,1) && !input(&missing,0xd6bb,1.1));
    assert(!input(&missing,0xee9d,1.5) && input(&missing,0xcf94,1.7)==LINK_UP);
    assert(power_off(&missing,6)==LINK_DOWN);
    assert(!input(&missing,0x54c1,10) && !input(&missing,0xce68,10.2));
    assert(!input(&missing,0x54c1,10.3) && !input(&missing,0xee9d,11.2));
    assert(input(&missing,0xcf94,11.4)==LINK_UP);
    Decoder isolated = {0};
    assert(!input(&isolated,0xee9d,1) && !input(&isolated,0xcf94,1.3));
    assert(!input(&isolated,0xcdf7,2) && !input(&isolated,0xd6bb,2.1));
    assert(!input(&isolated,0xee9d,6) && !input(&isolated,0xcf94,6.1));
    Decoder crossed = {0};
    assert(!input(&crossed,0x54c1,0) && !input(&crossed,0xcdf7,.1));
    assert(!input(&crossed,0xce68,.2) && !input(&crossed,0xd6bb,.3));
    puts("ok - simulated event sequences, noise, repeats and timeouts");
}
