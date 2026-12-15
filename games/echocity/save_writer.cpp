#include "save_writer.h"

#include "interiors.h"
#include "mobile.h"
#include <cerrno>
#include <fcntl.h>
#include <unistd.h>
#include <utility>

#include <lam/core/fs.h>

namespace echo {

lam::Result<std::string> read_save_file(const std::string &path) {
    // Android raylib wraps fopen for APK assets and uses game-thread platform state.
    // Saves are filesystem-only and must also work on the writer thread.
    const int fd=::open(path.c_str(),O_RDONLY);
    if (fd<0) return lam::make_error(errno==ENOENT ? lam::ErrorCode::NotFound:lam::ErrorCode::Io,"Cannot open save: "+path);
    std::array<char,4097> buffer{};
    std::size_t used=0;
    while (used<buffer.size()) {
        const auto count=::read(fd,buffer.data()+used,buffer.size()-used);
        if (count<0 && errno==EINTR) continue;
        if (count<0) {
            ::close(fd);
            return lam::make_error(lam::ErrorCode::Io,"Cannot read save: "+path);
        }
        if (count==0) break;
        used+=static_cast<std::size_t>(count);
    }
    ::close(fd);
    if (used==buffer.size()) return lam::make_error(lam::ErrorCode::Io,"Save exceeds the supported size: "+path);
    return std::string(buffer.data(),used);
}


SaveWriter::SaveWriter():thread_([this]{ run(); }) {}

SaveWriter::~SaveWriter() {
    {
        const std::lock_guard lock(mutex_);
        closing_=true;
    }
    changed_.notify_all();
    thread_.join();
}

void SaveWriter::submit(Slot slot,std::string path,std::string data) {
    {
        const std::lock_guard lock(mutex_);
        pending_[static_cast<std::size_t>(slot)]=Snapshot{std::move(path),std::move(data)};
    }
    changed_.notify_all();
}

void SaveWriter::flush() {
    std::unique_lock lock(mutex_);
    changed_.wait(lock,[this]{ return !busy_ && !pending_[0] && !pending_[1]; });
}

std::string SaveWriter::take_error() {
    const std::lock_guard lock(mutex_);
    return std::exchange(error_,{});
}

void SaveWriter::run() {
    std::unique_lock lock(mutex_);
    for (;;) {
        changed_.wait(lock,[this]{ return closing_ || pending_[0] || pending_[1]; });
        if (!pending_[0] && !pending_[1]) break;
        auto work=std::exchange(pending_,{});
        busy_=true;
        lock.unlock();
        std::string error;
        for (std::size_t i=0;i<work.size();++i) {
            const auto &snapshot=work[i];
            if (!snapshot) continue;
            const auto previous=read_save_file(snapshot->path);
            if (!previous && previous.error().code!=lam::ErrorCode::NotFound) {
                error=previous.error().message;
                continue;
            }
            if (previous && *previous!=snapshot->data) {
                const bool valid=i==static_cast<std::size_t>(Slot::Progress) ?
                    parse_progress(*previous).has_value():parse_mobile_settings(*previous).has_value();
                const auto copy=snapshot->path+(valid ? ".bak":".invalid");
                if (valid || !lam::file_exists(copy)) {
                    if (const auto saved=lam::write_file_atomic(copy,*previous); !saved) {
                        error=saved.error().message;
                        continue;
                    }
                }
            }
            if (const auto result=lam::write_file_atomic(snapshot->path,snapshot->data); !result)
                error=result.error().message;
        }
        lock.lock();
        if (!error.empty()) error_=std::move(error);
        busy_=false;
        changed_.notify_all();
    }
}

} // namespace echo
