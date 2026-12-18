#include "Session.hpp"
#include <algorithm>
#include <chrono>
#include <utility>

namespace cic {

Session::Session(unsigned short port) : client_(port) {
    // A long-poll for an unchanged screen must not block a controller press.
    frames_ = std::thread(&Session::monitor, this);
    try {
        controls_ = std::thread(&Session::dispatch, this);
    } catch (...) {
        shutdown();
        throw;
    }
}

Session::~Session() { shutdown(); }

void Session::shutdown() {
    {
        std::lock_guard<std::mutex> lock(mutex_);
        stopping_ = true;
        resetLocked(Stage::disconnected);
    }
    // Only in-flight Client calls may finish. Never retry or drain queued work.
    if (frames_.joinable()) frames_.join();
    if (controls_.joinable()) controls_.join();
}

void Session::resetLocked(Stage stage) {
    ++generation_;
    inputs_.clear();
    state_ = {};
    state_.stage = stage;
    changed_.notify_all();
}

void Session::connect() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (state_.stage == Stage::connecting || state_.stage == Stage::starting) return;
    resetLocked(Stage::connecting);
}

bool Session::start(const std::string& id) {
    std::lock_guard<std::mutex> lock(mutex_);
    const auto& ids = state_.ready;
    if (state_.stage != Stage::select || std::find(ids.begin(), ids.end(), id) == ids.end())
        return false;
    resetLocked(Stage::starting);
    state_.id = id;
    return true;
}

void Session::disconnect() {
    std::lock_guard<std::mutex> lock(mutex_);
    resetLocked(Stage::disconnected);
}

bool Session::send(Input input) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (input < Input::menu || input > Input::next || state_.stage != Stage::live ||
        inputs_.size() >= 12) return false;
    inputs_.push_back(input);
    changed_.notify_all();
    return true;
}

Snapshot Session::snapshot() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return state_;
}

void Session::failed(std::uint64_t generation, Stage stage) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (generation == generation_) resetLocked(stage);
}

void Session::monitor() {
    std::unique_lock<std::mutex> lock(mutex_);
    for (;;) {
        changed_.wait(lock, [this] {
            return stopping_ || state_.stage == Stage::connecting || state_.stage == Stage::starting;
        });
        if (stopping_) return;
        const auto token = generation_;
        auto id = state_.id;
        lock.unlock();
        try {
            watch(token, std::move(id));
        } catch (const NoListener&) {
            failed(token, Stage::offline);
        } catch (const std::exception&) {
            failed(token, Stage::error);
        }
        lock.lock();
    }
}

void Session::watch(std::uint64_t generation, std::string id) {
    if (id.empty()) {
        auto list = client_.catalog();
        std::lock_guard<std::mutex> lock(mutex_);
        if (generation != generation_) return;
        if (list.running.empty()) {
            state_.ready = std::move(list.ready);
            state_.stage = state_.ready.empty() ? Stage::empty : Stage::select;
            return;
        }
        if (!list.available(list.running)) {
            state_.stage = Stage::busy;
            return;
        }
        id = std::move(list.running);
    } else {
        client_.start(id); // Rechecks the current catalog before starting.
    }

    std::unique_lock<std::mutex> lock(mutex_);
    if (generation != generation_) return;
    state_.id = id;
    while (generation == generation_) {
        const auto since = state_.frame ? state_.frame->sequence : -1;
        lock.unlock();
        auto frame = client_.frame(since);
        lock.lock();
        if (generation != generation_) return;
        lock.unlock();
        // The global frame endpoint can return after another guest took over.
        const auto status = client_.status(id);
        lock.lock();
        if (generation != generation_) return;
        if (status.booting) {
            inputs_.clear();
            if (state_.stage == Stage::live) state_.frame.reset();
        }
        if (frame) state_.frame = std::make_shared<const Frame>(std::move(*frame));
        state_.progress = status.progress;
        state_.stage = status.booting ? Stage::booting : state_.frame ? Stage::live : Stage::waiting;
        changed_.wait_for(lock, std::chrono::milliseconds(16), [&] { return generation != generation_; });
    }
}

void Session::dispatch() {
    std::unique_lock<std::mutex> lock(mutex_);
    for (;;) {
        changed_.wait(lock, [this] { return stopping_ || !inputs_.empty(); });
        if (stopping_) return;
        const auto token = generation_;
        const auto input = inputs_.front();
        const auto id = state_.id;
        inputs_.pop_front();
        lock.unlock();
        try {
            client_.send(id, input); // Validates identity again, even before key-up.
        } catch (const NoListener&) {
            failed(token, Stage::offline);
        } catch (const std::exception&) {
            failed(token, Stage::error);
        }
        lock.lock();
    }
}

} // namespace cic
