#include "Client.hpp"
#include <json-c/json_object_iterator.h>
#include <json-c/json_tokener.h>

#include <cstddef>
#include <memory>
#include <stdexcept>
#include <string_view>
#include <utility>

namespace cic::wire {
namespace {

void require(bool valid) {
    if (!valid) throw std::runtime_error("Unexpected IDEmu response or changed guest");
}

// Only the root owns a reference. All field and array lookups borrow from it.
using Root = std::unique_ptr<json_object, decltype(&json_object_put)>;

// Even in strict mode json-c accepts single quotes, non-finite constants
// and duplicate object keys. Count members before the parser merges keys.
std::size_t countMembers(std::string_view bytes) {
    bool quoted = false;
    std::size_t count = 0;
    for (std::size_t i = 0; i < bytes.size(); ++i) {
        const char c = bytes[i];
        if (c == '"') quoted = !quoted;
        else if (!quoted) {
            require(c != '\'' && c != 'N' && c != 'I');
            if (c == ':') ++count;
        } else if (c == '\\') {
            // json-c uses C strings for keys. Reject decoded NULs, while
            // allowing literal backslashes in escaped Windows paths.
            require(bytes.substr(++i, 5) != "u0000");
        }
    }
    return count;
}

std::size_t countMembers(json_object* value) {
    std::size_t count = 0;
    if (json_object_is_type(value, json_type_object)) {
        auto it = json_object_iter_begin(value);
        const auto end = json_object_iter_end(value);
        for (; !json_object_iter_equal(&it, &end); json_object_iter_next(&it))
            count += 1 + countMembers(json_object_iter_peek_value(&it));
    } else if (json_object_is_type(value, json_type_array)) {
        for (std::size_t i = 0; i < json_object_array_length(value); ++i)
            count += countMembers(json_object_array_get_idx(value, i));
    }
    return count;
}

Root object(const std::string& bytes) {
    require(!bytes.empty() && bytes.size() <= 1024 * 1024 && bytes.find('\0') == bytes.npos);
    const auto members = countMembers(bytes);
    std::unique_ptr<json_tokener, decltype(&json_tokener_free)> parser(
        json_tokener_new_ex(32), json_tokener_free);
    require(parser != nullptr);
    json_tokener_set_flags(parser.get(), JSON_TOKENER_STRICT | JSON_TOKENER_VALIDATE_UTF8);
    Root root(json_tokener_parse_ex(parser.get(), bytes.data(), static_cast<int>(bytes.size())),
              json_object_put);
    require(json_tokener_get_error(parser.get()) == json_tokener_success &&
            json_tokener_get_parse_end(parser.get()) == bytes.size() &&
            json_object_is_type(root.get(), json_type_object) && countMembers(root.get()) == members);
    return root;
}

json_object* field(json_object* parent, const char* key) {
    json_object* value = nullptr;
    if (json_object_is_type(parent, json_type_object))
        json_object_object_get_ex(parent, key, &value);
    return value;
}

std::string_view text(json_object* value) {
    if (!json_object_is_type(value, json_type_string)) return {};
    return {json_object_get_string(value), static_cast<std::size_t>(json_object_get_string_len(value))};
}

std::string identifier(json_object* value) {
    const auto name = text(value);
    require(!name.empty() && name.size() <= 128);
    std::string id(name);
    require(validId(id));
    return id;
}

double number(json_object* value) {
    require(json_object_is_type(value, json_type_int) || json_object_is_type(value, json_type_double));
    return json_object_get_double(value);
}

} // namespace

Catalog catalog(const std::string& json) {
    const auto root = object(json);
    auto* envs = field(root.get(), "envs");
    require(json_object_is_type(envs, json_type_array) && json_object_array_length(envs) <= 512);
    Catalog out;
    for (std::size_t i = 0; i < json_object_array_length(envs); ++i) {
        auto* env = json_object_array_get_idx(envs, i);
        require(json_object_is_type(env, json_type_object));
        if (text(field(env, "kind")) != "cic" ||
            text(field(field(env, "build"), "state")) != "ready") continue;
        auto id = identifier(field(env, "id"));
        require(!out.available(id));
        out.ready.push_back(std::move(id));
    }
    // Only an explicit null confirms no guest is running.
    json_object* running = nullptr;
    require(json_object_object_get_ex(root.get(), "running", &running));
    if (running) out.running = identifier(running);
    return out;
}

Packages packages(const std::string& json) {
    const auto root = object(json);
    auto* items = field(root.get(), "items");
    require(text(field(root.get(), "kind")) == "cic" &&
            json_object_is_type(items, json_type_array) && json_object_array_length(items) == 2);
    Packages result;
    std::string previous;
    for (std::size_t i = 0; i < 2; ++i) {
        auto* item = json_object_array_get_idx(items, i);
        const auto key = identifier(field(item, "id"));
        const auto version = identifier(field(item, "version"));
        require(key.size() == 8 && key.find_first_not_of("0123456789abcdefABCDEF") == key.npos &&
                key != previous && version.size() == 11 &&
                version.find_first_not_of("0123456789_") == version.npos &&
                (result.version.empty() || result.version == version));
        previous = key;
        result.version = version;
        auto* found = field(item, "found");
        require(json_object_is_type(found, json_type_boolean));
        if (!json_object_get_boolean(found)) result.missing.push_back(key);
    }
    return result;
}

Runtime runtime(const std::string& json, const std::string& expected) {
    const auto root = object(json);
    require(text(field(root.get(), "kind")) == "cic" && identifier(field(root.get(), "env")) == expected);
    auto* display = field(root.get(), "disp");
    require(json_object_is_type(display, json_type_array) && json_object_array_length(display) == 2 &&
            number(json_object_array_get_idx(display, 0)) == width &&
            number(json_object_array_get_idx(display, 1)) == height);
    const auto state = text(field(root.get(), "state"));
    require(state == "booting" || state == "running");
    const auto pct = number(field(root.get(), "boot_pct"));
    require(pct >= 0 && pct <= 100);
    return {state == "booting", static_cast<int>(pct)};
}

void accepted(const std::string& json) {
    const auto root = object(json);
    auto* ok = field(root.get(), "ok");
    require(json_object_is_type(ok, json_type_boolean) && json_object_get_boolean(ok));
}

} // namespace cic::wire
