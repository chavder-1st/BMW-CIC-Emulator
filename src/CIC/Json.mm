#import <Foundation/Foundation.h>
#include "Client.hpp"
#include <stdexcept>

namespace cic::wire {

static void require(bool valid) {
    if (!valid) throw std::runtime_error("Unexpected IDEmu response or changed guest");
}

static NSDictionary* object(const std::string& bytes) {
    NSData* data = [NSData dataWithBytesNoCopy:const_cast<char*>(bytes.data())
                                       length:bytes.size() freeWhenDone:NO];
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    require([root isKindOfClass:NSDictionary.class]);
    return root;
}

static std::string identifier(id value) {
    require([value isKindOfClass:NSString.class] && [value length] <= 128);
    const char* bytes = [value UTF8String];
    require(bytes != nullptr);
    std::string text(bytes, [value lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
    require(validId(text));
    return text;
}

Catalog catalog(const std::string& json) {
    NSDictionary* root = object(json);
    NSArray* envs = root[@"envs"];
    require([envs isKindOfClass:NSArray.class] && envs.count <= 512);
    Catalog out;
    for (NSDictionary* env in envs) {
        require([env isKindOfClass:NSDictionary.class]);
        if (![env[@"kind"] isEqual:@"cic"]) continue;
        NSDictionary* build = env[@"build"];
        if (![build isKindOfClass:NSDictionary.class] || ![build[@"state"] isEqual:@"ready"]) continue;
        auto name = identifier(env[@"id"]);
        require(!out.available(name));
        out.ready.push_back(std::move(name));
    }
    if (root[@"running"] != NSNull.null) out.running = identifier(root[@"running"]);
    return out;
}

Packages packages(const std::string& json) {
    NSDictionary* root = object(json);
    NSArray* items = root[@"items"];
    require([root[@"kind"] isEqual:@"cic"] && [items isKindOfClass:NSArray.class] &&
            items.count == 2);
    Packages result;
    std::string previous;
    for (NSDictionary* item in items) {
        require([item isKindOfClass:NSDictionary.class]);
        const auto key = identifier(item[@"id"]);
        const auto version = identifier(item[@"version"]);
        require(key.size() == 8 && key.find_first_not_of("0123456789abcdefABCDEF") == key.npos &&
                key != previous && version.size() == 11 &&
                version.find_first_not_of("0123456789_") == version.npos &&
                (result.version.empty() || result.version == version));
        previous = key;
        result.version = version;
        NSNumber* found = item[@"found"];
        require([found isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)found) == CFBooleanGetTypeID());
        if (!found.boolValue) result.missing.push_back(key);
    }
    return result;
}

Runtime runtime(const std::string& json, const std::string& expected) {
    NSDictionary* root = object(json);
    require([root[@"kind"] isEqual:@"cic"] && identifier(root[@"env"]) == expected);
    require([root[@"disp"] isEqual:@[@(width), @(height)]]);
    const bool starting = [root[@"state"] isEqual:@"booting"];
    require(starting || [root[@"state"] isEqual:@"running"]);
    NSNumber* pct = root[@"boot_pct"];
    require([pct isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)pct) != CFBooleanGetTypeID()
            && pct.doubleValue >= 0 && pct.doubleValue <= 100);
    return {starting, pct.intValue};
}

void accepted(const std::string& json) {
    require(object(json)[@"ok"] == (__bridge id)kCFBooleanTrue);
}

} // namespace cic::wire
