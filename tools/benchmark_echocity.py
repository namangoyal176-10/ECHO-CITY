"""Compare two EchoCity builds using the same bounded scripted route and launch flags."""

import argparse
from pathlib import Path
import re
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


def run_pursuit(executable, frames):
    result = subprocess.run([str(executable.resolve()), str(frames)], capture_output=True,
                            text=True, check=False, timeout=90)
    match = re.search(r"ticks=(\d+) pursued=(\d+) strikes=\d+ seconds=([0-9.]+)", result.stdout)
    if result.returncode or not match or int(match[1]) != frames:
        raise RuntimeError(f"{executable.name} did not complete the pursuit route.\n{result.stdout}{result.stderr}")
    return float(match[3]), int(match[2])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--pursuit", action="store_true",
                        help="compare two echocity_pursuit_bench executables with AI and poses enabled")
    parser.add_argument("--include-pose", action="store_true",
                        help="exercise the camera and avatar presentation even in Step 1E headless runs")
    parser.add_argument("--frames", type=int, default=1200)
    parser.add_argument("--runs", type=int, default=5)
    args = parser.parse_args()
    if args.pursuit and (args.frames < 300 or args.frames % 300):
        parser.error("use a multiple of 300 ticks for complete pursuit cycles")
    if args.frames < 180 or args.runs < 1:
        parser.error("use at least 180 frames and one measured run")

    builds = (args.baseline, args.current)
    samples = ([], [])
    pursuits = ([], [])

    def measure(build, frames):
        if args.pursuit:
            return run_pursuit(build, frames)
        return run(build, frames, args.headless, args.include_pose), None

    for build in builds:
        measure(build, min(args.frames, 1200))
    for iteration in range(args.runs):
        order = (0, 1) if iteration % 2 == 0 else (1, 0)
        for index in order:
            duration, pursued = measure(builds[index], args.frames)
            samples[index].append(duration)
            if pursued is not None:
                pursuits[index].append(pursued)

    unit = "headless steps/s" if args.headless or args.pursuit else "launch-inclusive frames/s"
    labels = (f"Baseline ({args.baseline.name})", f"Current ({args.current.name})")
    for label, values, counts in zip(labels, samples, pursuits):
        median = statistics.median(values)
        sample_text = ", ".join(f"{seconds:.3f}" for seconds in values)
        print(f"{label}: median {median:.3f} s | {args.frames / median:,.0f} {unit} | samples (s) {sample_text}")
        if counts:
            print(f"  Pursued ticks per run: {counts}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
