"""Compare two EchoCity builds using the same bounded scripted route and launch flags."""

import argparse
from pathlib import Path
import statistics
import subprocess
import sys
import time


def run(executable, frames, headless, include_pose):
    command = [str(executable.resolve()), "--step", "--smoke", "--frames", str(frames), "--no-vsync", "--mute"]
    if headless:
        command.append("--headless")
    if include_pose:
        command.append("--include-pose")
    started = time.perf_counter()
    try:
        result = subprocess.run(command, capture_output=True, text=True, check=False, timeout=90)
    except subprocess.TimeoutExpired as error:
        raise RuntimeError(f"{executable.name} timed out after 90 seconds") from error
    elapsed = time.perf_counter() - started
    if (result.returncode or f"ticks={frames} " not in result.stdout
            or "grounded=1 cameras=1" not in result.stdout):
        raise RuntimeError(f"{executable.name} did not complete the smoke route.\n{result.stdout}{result.stderr}")
    return elapsed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--include-pose", action="store_true",
                        help="exercise the camera and avatar presentation even in Step 1E headless runs")
    parser.add_argument("--frames", type=int, default=1200)
    parser.add_argument("--runs", type=int, default=5)
    args = parser.parse_args()
    if args.frames < 180 or args.runs < 1:
        parser.error("use at least 180 frames and one measured run")

    builds = (args.baseline, args.current)
    samples = ([], [])
    for build in builds:
        run(build, min(args.frames, 1000), args.headless, args.include_pose)
    for iteration in range(args.runs):
        order = (0, 1) if iteration % 2 == 0 else (1, 0)
        for index in order:
            samples[index].append(run(builds[index], args.frames, args.headless, args.include_pose))

    unit = "headless steps/s" if args.headless else "launch-inclusive frames/s"
    for label, values in zip((f"Baseline ({args.baseline.name})", f"Current ({args.current.name})"), samples):
        median = statistics.median(values)
        sample_text = ", ".join(f"{seconds:.3f}" for seconds in values)
        print(f"{label}: median {median:.3f} s | {args.frames / median:,.0f} {unit} | samples (s) {sample_text}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
