// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cerrno>
#include <cstdio>

// Hold all four streams live. Each must retain its own full binary image.
extern "C" int check_scratch() {
    std::FILE *streams[4];
    unsigned char block[1024];
    for (unsigned i = 0; i < 4; ++i) {
        streams[i] = std::tmpfile();
        if (!streams[i])
            return 50;
        for (unsigned j = 0; j < sizeof block; ++j)
            block[j] = static_cast<unsigned char>(j + i);
        for (unsigned n = 0; n < 64; ++n)
            if (std::fwrite(block, sizeof block, 1, streams[i]) != 1)
                return 51;
    }
#ifdef __ANOMALOUS__
    errno = 0;
    if (std::tmpfile() || errno != EMFILE)
        return 52;
    errno = 0;
    if (std::fputc(1, streams[0]) != EOF || errno != ENOSPC || !std::ferror(streams[0]))
        return 53;
#endif
    for (unsigned i = 0; i < 4; ++i) {
        auto *stream = streams[i];
        if (std::ftell(stream) != 65536)
            return 54;
        std::rewind(stream);
        if (std::ferror(stream))
            return 55;
        for (unsigned n = 0; n < 64; ++n) {
            if (std::fread(block, sizeof block, 1, stream) != 1)
                return 56;
            for (unsigned j = 0; j < sizeof block; ++j)
                if (block[j] != static_cast<unsigned char>(j + i))
                    return 57;
        }
        if (std::fgetc(stream) != EOF || !std::feof(stream) || std::fclose(stream))
            return 58;
    }
    auto *fresh = std::tmpfile();
    if (!fresh || std::fgetc(fresh) != EOF || !std::feof(fresh))
        return 59;
    std::rewind(fresh);
    if (std::fprintf(fresh, "%01024u", 7U) != 1024 || std::fseek(fresh, 0, SEEK_SET) ||
        std::fread(block, sizeof block, 1, fresh) != 1 || std::fclose(fresh))
        return 60;
    for (unsigned i = 0; i < sizeof block; ++i)
        if (block[i] != (i == 1023 ? '7' : '0'))
            return 61;
    return 0;
}
