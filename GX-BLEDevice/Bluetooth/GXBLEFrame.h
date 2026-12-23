#pragma once
#include <stdint.h>
#include <string.h>

// BK7252N V1.2 固件最多回传 32 字节，含 6 字节协议开销。
enum { GXMaxPayload = 26, GXMaxFrame = GXMaxPayload + 6 };
typedef enum {
    GXSetName = 1, GXSetPassword, GXSetChannel,
    GXReadName = 0xA1, GXReadPassword, GXReadChannel
} GXWiFiCommand;

static inline uint8_t GXXor(const uint8_t *bytes, size_t count) {
    uint8_t result = 0;
    while (count--) result ^= *bytes++;
    return result;
}

static inline size_t GXEncode(uint8_t *out, uint8_t seq, GXWiFiCommand cmd,
                              const uint8_t *data, size_t count) {
    const uint8_t query = 1;
    if (cmd >= GXReadName) {
        data = &query;
        count = 1;
    }
    if (!data || !count || count > GXMaxPayload) return 0;
    out[0] = 0xCC;
    out[1] = 0x5A;
    out[2] = seq;
    out[3] = cmd;
    out[4] = (uint8_t)(count + 1);
    memcpy(out + 5, data, count);
    out[5 + count] = GXXor(out + 2, count + 3);
    return count + 6;
}

// 只寻找当前请求的应答。跳过噪声、旧序号和坏帧，保留末尾分片。
static inline size_t GXFindReply(const uint8_t *bytes, size_t count, uint8_t seq,
                                 GXWiFiCommand cmd, size_t *offset) {
    *offset = count;
    const uint8_t header[] = {0xCC, 0x5A, seq, (uint8_t)cmd};
    for (size_t i = 0; i < count; i++) {
        size_t left = count - i;
        const uint8_t *p = bytes + i;
        if (memcmp(p, header, left < 4 ? left : 4)) continue;
        if (left >= 5 && (!p[4] || p[4] > GXMaxPayload + 1)) continue;
        if (left < 5 || left < 5u + p[4]) {
            if (*offset == count) *offset = i;
            continue;
        }
        if (GXXor(p + 2, 3u + p[4]) == 0) {
            *offset = i;
            return 5u + p[4];
        }
    }
    return 0;
}
