@import Foundation;
#include "i2c.h"
#include <assert.h>
static void checksum(UInt8 *p) {
    p[10] = 0x50;
    for (int i = 0; i < 10; ++i) { p[10] ^= p[i]; }
}
int main(void) {
    @autoreleasepool {
        UInt8 p[11] = {0x6e, 0x88, 0x02, 0, 0x60, 0, 0x12, 0x34, 0, 21, 0};
        checksum(p);
        DDCValue v = convertI2CtoDDC(p, sizeof(p), INPUT);
        assert(v.curValue == 21 && v.maxValue == 0x1234);
        p[9] = 17; checksum(p);
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == 17);
        assert(convertI2CtoDDC(p, 10, INPUT).curValue == -1);
        p[4] = LUMINANCE; checksum(p);
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == -1);
        p[4] = INPUT; p[3] = 1; checksum(p);
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == -1);
        p[3] = 0; checksum(p); p[10] ^= 1;
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == -1);
        p[1] = 0x80; checksum(p);
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == -1);
        memset(p, 0, sizeof(p));
        assert(convertI2CtoDDC(p, sizeof(p), INPUT).curValue == -1);
        puts("DDC reply validation passed (no hardware access)");
    }
}
