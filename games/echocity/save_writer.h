#pragma once

#include <array>
#include <condition_variable>
#include <mutex>
#include <optional>
#include <string>
#include <thread>

#include <lam/core/fs.h>

namespace echo {

lam::Result<std::string> read_save_file(const std::string &path);

// One pending snapshot per file. Disk writes never hold the queue mutex.
class SaveWriter {
public:
    enum class Slot { Progress, Settings, Character, Count };
    SaveWriter();
    ~SaveWriter();
    void submit(Slot slot,std::string path,std::string data);
    void flush();
    std::string take_error();

private:
    struct Snapshot { std::string path,data; };
    void run();
    bool has_pending() const;

    std::mutex mutex_;
    std::condition_variable changed_;
    std::array<std::optional<Snapshot>,static_cast<std::size_t>(Slot::Count)> pending_;
    std::string error_;
    bool busy_=false,closing_=false;
    std::thread thread_;
};

} // namespace echo
