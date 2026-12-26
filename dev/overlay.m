#import <Foundation/Foundation.h>
#import <CommonCrypto/CommonDigest.h>
#include <zlib.h>

// The game supplies its options XML. Reuse the PCNative HUD row transformation
// only after checking the original fragment, then check the resulting archive
// against the full build's catalog in the importer.
static void put32(NSMutableData *output, uint32_t value) {
    uint32_t little = CFSwapInt32HostToLittle(value);
    [output appendBytes:&little length:sizeof little];
}

static NSData *makeArchive(NSData *xml) {
    uLongf length = compressBound(xml.length);
    NSMutableData *compressed = [NSMutableData dataWithLength:length];
    if (compress2(compressed.mutableBytes, &length, xml.bytes, xml.length, 9) != Z_OK) return nil;
    compressed.length = length;
    const char names[] = "ui\0gmgui_dialog_options.xml\0__fukroot__";
    const uint32_t null = UINT32_MAX;
    uint32_t header[] = {
        0x12345678, 0x20, 3, 1, sizeof names, 2,
        null, 1, null, 28, null, 2, 0, 0, null, null, 1, 3,
        0, 0, 0, 0, 0, 0, (uint32_t)xml.length, (uint32_t)length, 1
    };
    NSMutableData *output = [NSMutableData data];
    for (size_t i = 0; i < sizeof header / sizeof *header; i++) put32(output, header[i]);
    NSUInteger offset = (output.length + 4 + sizeof names + 15) & ~(NSUInteger)15;
    put32(output, (uint32_t)(offset >> 4));
    [output appendBytes:names length:sizeof names];
    output.length = offset;
    [output appendData:compressed];
    output.length = (output.length + 15) & ~(NSUInteger)15;
    return output;
}

static NSData *addHUDRow(NSString *original) {
    NSString *alias = @"<CInstance alias=\"gr_seasonal_events\"";
    NSRange chooser = [original rangeOfString:alias];
    if (chooser.location == NSNotFound || [original componentsSeparatedByString:alias].count != 2) return nil;
    NSRange group = [original rangeOfString:@"<HGroup " options:NSBackwardsSearch range:NSMakeRange(0, chooser.location)];
    if (group.location == NSNotFound) return nil;
    NSRange newline = [original rangeOfString:@"\r\n" options:NSBackwardsSearch range:NSMakeRange(0, group.location)];
    NSRange end = [original rangeOfString:@"</HGroup>\r\n" options:0 range:NSMakeRange(chooser.location, original.length - chooser.location)];
    if (newline.location == NSNotFound || end.location == NSNotFound) return nil;
    NSString *row = [original substringWithRange:NSMakeRange(NSMaxRange(newline), NSMaxRange(end) - NSMaxRange(newline))];
    if ([row componentsSeparatedByString:@"gr_seasonal_events"].count != 2 ||
        [row componentsSeparatedByString:@"ID_OPTIONS_TAB_DISPLAY_ENABLE_SPECIALS"].count != 2) return nil;
    row = [[row stringByReplacingOccurrencesOfString:@"gr_seasonal_events" withString:@"gr_metal_hud"]
        stringByReplacingOccurrencesOfString:@"ID_OPTIONS_TAB_DISPLAY_ENABLE_SPECIALS" withString:@"ID_PCNATIVE_SHOW_METAL_HUD"];
    NSMutableString *result = [NSMutableString string];
    NSUInteger offset = 0, insertions = 0;
    for (NSString *line in [original componentsSeparatedByString:@"\r\n"]) {
        if (offset >= original.length) break;
        NSString *includingBreak = [line stringByAppendingString:@"\r\n"];
        if (offset + includingBreak.length > original.length) includingBreak = line;
        [result appendString:includingBreak];
        offset += includingBreak.length;
        if (offset == NSMaxRange(end)) { [result appendString:row]; insertions++; }
        if ([line containsString:@"alias=\"/sc_dialog_options/gr_layers/gr_controls/gr_seasonal_events/la\""] ||
            [line containsString:@"<NavNode id=\"gr_controls/gr_seasonal_events/btn_selection\""]) {
            [result appendString:[includingBreak stringByReplacingOccurrencesOfString:@"gr_seasonal_events" withString:@"gr_metal_hud"]];
            insertions++;
        }
    }
    return insertions == 4 ? [result dataUsingEncoding:NSUTF8StringEncoding] : nil;
}

NSData *pr4_overlay(NSURL *archive, NSError **error) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:archive error:error];
    if (!handle || ![handle seekToOffset:0x57f83e00 error:error]) return nil;
    NSData *input = [handle readDataUpToLength:5465 error:error];
    [handle closeFile];
    if (input.length != 5465) return nil;
    NSMutableData *xml = [NSMutableData dataWithLength:94297];
    uLongf length = xml.length;
    uLong compressed = input.length;
    if (uncompress2(xml.mutableBytes, &length, input.bytes, &compressed) != Z_OK ||
        length != xml.length || compressed != input.length) return nil;
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(xml.bytes, (CC_LONG)xml.length, hash);
    NSMutableString *hex = [NSMutableString string];
    for (size_t i = 0; i < sizeof hash; i++) [hex appendFormat:@"%02x", hash[i]];
    if (![hex isEqualToString:@"a3d10e8d3f1c22ced55d5dd5fced5e4ce750767d9fb2c2af5c0c9e7ec67f39a2"]) return nil;
    NSString *text = [[NSString alloc] initWithData:xml encoding:NSUTF8StringEncoding];
    NSData *modified = addHUDRow(text);
    return modified ? makeArchive(modified) : nil;
}
