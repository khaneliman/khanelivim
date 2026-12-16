import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import termios
from datetime import datetime
from pathlib import Path

from rich.console import Console
from rich.table import Table

console = Console()
CACHE_DIR = Path.home() / ".cache" / "khanelivim" / "profiles"


def get_baseline_file(event, profile="default"):
    """Get baseline file path for a specific event and profile"""
    baseline_path = CACHE_DIR / f"baseline-{profile}-{event}.json"
    # Fallback for default profile to legacy naming without profile
    if profile == "default" and not baseline_path.exists():
        legacy_path = CACHE_DIR / f"baseline-{event}.json"
        if legacy_path.exists():
            return legacy_path
    return baseline_path


def build_nvim(profile="default", package=None):
    """Build nixvim and return the path to the editor."""
    command = ["nix", "build", "--no-link", "--print-out-paths"]
    if package or profile == "default":
        command.append(package or ".#default")
    else:
        expression = (
            "let f = builtins.getFlake (toString ./.); "
            "in f.lib.mkNixvimPackage { "
            f'system = builtins.currentSystem; profile = "{profile}"; }}'
        )
        command.extend(["--impure", "--expr", expression])
    console.print(f"[blue]Building khanelivim ({package or profile})...[/blue]")
    try:
        path = subprocess.check_output(command, text=True).strip()
    except subprocess.CalledProcessError:
        sys.exit("Failed to build nixvim")
    return Path(path) / "bin" / "nvim"


def reset_terminal_modes():
    # termios does not reset mouse, focus, paste, keypad or screen modes.
    output = sys.stdout if sys.stdout.isatty() else sys.stderr
    if output.isatty():
        output.write(
            "\x1b[?1000l\x1b[?1002l\x1b[?1003l\x1b[?1006l\x1b[?1004l\x1b[?2004l"
            "\x1b[?1l\x1b>\x1b[0m\x1b[?1049l\x1b[?25h"
        )
        output.flush()


def stop_editor(editor, tty):
    # Give Neovim a chance to leave its alternate screen and reset input modes.
    editor.terminate()
    try:
        editor.wait(timeout=2)
    except subprocess.TimeoutExpired:
        editor.kill()
        editor.wait(timeout=2)
    finally:
        if tty is not None:
            termios.tcsetattr(sys.stdin, termios.TCSANOW, tty)
            if editor.returncode is None or editor.returncode < 0:
                reset_terminal_modes()


def run_profile(nvim_bin, output_path, event="ui", interactive=False):
    """Run a single profiling iteration"""
    env = {
        "PROF": "1",
        "PROF_EVENT": event,
        "PROF_OUTPUT": str(output_path),
        "PROF_FORMAT": "json",
        "PROF_AUTO_QUIT": "1",
    }

    output_path.unlink(missing_ok=True)
    cmd = [
        str(nvim_bin),
        "-i",
        "NONE",
        "-n",
        "-c",
        "if !exists(':ProfilerExportJson') | cquit 1 | endif",
    ]
    if interactive:
        console.print("[dim]Starting nvim (will auto-quit after profiling)...[/dim]")
    else:
        cmd.append("--headless")

    tty = termios.tcgetattr(sys.stdin) if interactive and sys.stdin.isatty() else None
    output = None if interactive else subprocess.DEVNULL
    editor = subprocess.Popen(
        cmd, stdout=output, stderr=output, env={**os.environ, **env}
    )
    try:
        editor.wait(timeout=20)
    except (subprocess.TimeoutExpired, KeyboardInterrupt) as error:
        stop_editor(editor, tty)
        if isinstance(error, KeyboardInterrupt):
            raise
        console.print(
            f"[red]Timed out after {error.timeout}s waiting for {event} profiling. "
            "Check Neovim startup errors and that the package provides "
            ":ProfilerExportJson.[/red]"
        )
        return False

    if editor.returncode != 0 or not output_path.is_file():
        console.print(
            f"[red]Neovim exited with code {editor.returncode} without a "
            "successful export. Check startup errors and :ProfilerExportJson.[/red]"
        )
        return False
    return True


def load_profile(path):
    """Load a profile JSON file"""
    try:
        with open(path) as f:
            return json.load(f)
    except (json.JSONDecodeError, FileNotFoundError) as e:
        console.print(f"[red]Failed to load profile {path}: {e}[/red]")
        return None


def average_profiles(profiles):
    """Average multiple profile runs"""
    if not profiles:
        return None

    avg = {
        "timestamp": datetime.now().astimezone().isoformat(),
        "event": profiles[0].get("event", "unknown"),
        "endpoint": profiles[0].get("endpoint"),
        "iterations": len(profiles),
        "startup_time_ms": 0,
        "total_trace_time_ms": 0,
        "trace_count": 0,
        "by_plugin": {},
        "traces": [],
    }

    # Average startup times
    startup_times = [
        p.get("startup_time_ms", 0) for p in profiles if p.get("startup_time_ms")
    ]
    if startup_times:
        avg["startup_time_ms"] = sum(startup_times) / len(startup_times)

    # Average trace times
    trace_times = [p.get("total_trace_time_ms", 0) for p in profiles]
    avg["total_trace_time_ms"] = sum(trace_times) / len(trace_times)

    # Average by plugin
    plugin_data = {}
    for profile in profiles:
        for plugin in profile.get("by_plugin", []):
            name = plugin.get("name", "unknown")
            if name not in plugin_data:
                plugin_data[name] = {"times": [], "counts": []}
            plugin_data[name]["times"].append(plugin.get("time_ms", 0))
            plugin_data[name]["counts"].append(plugin.get("count", 0))

    avg["by_plugin"] = []
    for name, data in plugin_data.items():
        avg["by_plugin"].append(
            {
                "name": name,
                "time_ms": sum(data["times"]) / len(data["times"]),
                "count": int(sum(data["counts"]) / len(data["counts"])),
            }
        )
    avg["by_plugin"].sort(key=lambda x: x["time_ms"], reverse=True)

    # Use traces from first profile (structure is complex to average)
    if profiles:
        avg["traces"] = profiles[0].get("traces", [])
        avg["trace_count"] = profiles[0].get("trace_count", 0)

    return avg


def compare_profiles(baseline, current):
    """Compare two profiles and return diff data"""
    if not baseline or not current:
        return None

    diff = {
        "baseline_time_ms": baseline.get("startup_time_ms", 0),
        "current_time_ms": current.get("startup_time_ms", 0),
        "delta_ms": 0,
        "delta_percent": 0,
        "improvements": [],
        "regressions": [],
    }

    base_time = baseline.get("startup_time_ms", 0)
    curr_time = current.get("startup_time_ms", 0)

    if base_time > 0:
        diff["delta_ms"] = curr_time - base_time
        diff["delta_percent"] = ((curr_time - base_time) / base_time) * 100

    # Compare by plugin
    base_plugins = {p["name"]: p for p in baseline.get("by_plugin", [])}
    curr_plugins = {p["name"]: p for p in current.get("by_plugin", [])}

    all_plugins = set(base_plugins.keys()) | set(curr_plugins.keys())

    for name in all_plugins:
        base_p = base_plugins.get(name, {"time_ms": 0})
        curr_p = curr_plugins.get(name, {"time_ms": 0})

        base_ms = base_p.get("time_ms", 0)
        curr_ms = curr_p.get("time_ms", 0)
        delta = curr_ms - base_ms

        entry = {
            "name": name,
            "baseline_ms": base_ms,
            "current_ms": curr_ms,
            "delta_ms": delta,
        }

        if delta < -0.1:  # Improvement threshold
            diff["improvements"].append(entry)
        elif delta > 0.1:  # Regression threshold
            diff["regressions"].append(entry)

    # Sort by absolute delta
    diff["improvements"].sort(key=lambda x: x["delta_ms"])
    diff["regressions"].sort(key=lambda x: x["delta_ms"], reverse=True)

    return diff


def print_profile_summary(profile, title="Profile Summary"):
    """Print a profile summary using rich tables"""
    console.print(f"\n[bold blue]=== {title} ===[/bold blue]")

    if profile.get("startup_time_ms"):
        endpoint = profile.get("endpoint")
        label = f"Config start to {endpoint}" if endpoint else "Reported time"
        console.print(f"{label}: [green]{profile['startup_time_ms']:.2f}ms[/green]")
    console.print(f"Requested event: {profile.get('event', 'unknown')}")
    console.print(f"Total trace time: {profile.get('total_trace_time_ms', 0):.2f}ms")

    # Plugin table
    table = Table(title="Top Plugins by Time")
    table.add_column("Plugin", style="cyan")
    table.add_column("Time (ms)", justify="right", style="green")
    table.add_column("Calls", justify="right")

    for plugin in profile.get("by_plugin", [])[:15]:
        table.add_row(
            plugin["name"],
            f"{plugin['time_ms']:.3f}",
            str(plugin.get("count", 0)),
        )

    console.print(table)


def print_comparison(diff):
    """Print comparison results"""
    console.print("\n[bold blue]=== Profile Comparison ===[/bold blue]")

    base_ms = diff["baseline_time_ms"]
    curr_ms = diff["current_time_ms"]
    delta_ms = diff["delta_ms"]
    delta_pct = diff["delta_percent"]

    color = "green" if delta_ms <= 0 else "red"
    sign = "+" if delta_ms > 0 else ""

    console.print(f"Baseline: {base_ms:.2f}ms")
    console.print(f"Current:  {curr_ms:.2f}ms")
    console.print(
        f"Delta:    [{color}]{sign}{delta_ms:.2f}ms ({sign}{delta_pct:.1f}%)[/{color}]"
    )

    if diff["improvements"]:
        console.print("\n[green]Top Improvements:[/green]")
        for entry in diff["improvements"][:5]:
            console.print(
                f"  {entry['name']}: "
                f"{entry['baseline_ms']:.2f}ms -> "
                f"{entry['current_ms']:.2f}ms "
                f"([green]{entry['delta_ms']:.2f}ms[/green])"
            )

    if diff["regressions"]:
        console.print("\n[red]Top Regressions:[/red]")
        for entry in diff["regressions"][:5]:
            console.print(
                f"  {entry['name']}: "
                f"{entry['baseline_ms']:.2f}ms -> "
                f"{entry['current_ms']:.2f}ms "
                f"([red]+{entry['delta_ms']:.2f}ms[/red])"
            )


def main():
    parser = argparse.ArgumentParser(
        description="Profile khanelivim startup performance"
    )
    parser.add_argument(
        "--baseline",
        action="store_true",
        help="Save current profile as baseline",
    )
    parser.add_argument(
        "--compare",
        action="store_true",
        help="Compare against baseline",
    )
    parser.add_argument(
        "--event",
        choices=["ui", "deferred", "lazy"],
        default="ui",
        help="Profiling event (default: ui; lazy is an alias for deferred)",
    )
    parser.add_argument(
        "--profile",
        choices=["default", "minimal", "basic", "standard", "full", "debug"],
        default="default",
        help="Profile preset to build and profile (default: default)",
    )
    parser.add_argument(
        "--package",
        default=None,
        help="Optional explicit flake package ref to profile. "
        "Overrides --profile when provided.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        help="Output directory for profile data",
    )
    parser.add_argument(
        "--iterations",
        type=int,
        default=None,
        help="Number of profiling iterations (default: 10 for baseline, 5 otherwise)",
    )
    parser.add_argument(
        "-i",
        "--interactive",
        action="store_true",
        help="Run nvim interactively in terminal (for accurate profiling)",
    )
    args = parser.parse_args()
    if args.profile == "minimal" and not args.package:
        parser.error(
            "minimal has no profiler exporter; use --profile basic or standard"
        )
    if args.event == "lazy":
        args.event = "deferred"

    if args.event == "deferred" and not args.interactive:
        if args.baseline or args.compare:
            parser.error("deferred baselines and comparisons require -i (a terminal)")
        console.print(
            "[yellow]Headless deferred traces use a timer, not UI startup timing.[/yellow]"
        )

    if args.iterations is None:
        args.iterations = 10 if args.baseline else 5

    if args.iterations < 1:
        parser.error("--iterations must be positive")

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    profile = args.profile
    if args.package:
        # Key by the requested ref, not the store path that changes on rebuild.
        profile = "package-" + hashlib.sha256(args.package.encode()).hexdigest()[:16]
    nvim_bin = build_nvim(args.profile, args.package)
    console.print(f"[green]Built:[/green] {nvim_bin}")
    console.print(f"[blue]Profile:[/blue] {args.package or args.profile}")

    # Run profiling iterations
    console.print(
        f"\n[blue]Running {args.iterations} profiling iterations "
        f"(event: {args.event})...[/blue]"
    )

    profiles = []
    with tempfile.TemporaryDirectory(dir=CACHE_DIR) as tmpdir:
        for i in range(args.iterations):
            output_path = Path(tmpdir) / f"profile_{i}.json"
            console.print(f"  Iteration {i + 1}...", end=" ")

            success = run_profile(
                nvim_bin,
                output_path,
                event=args.event,
                interactive=args.interactive,
            )

            if not success:
                sys.exit(1)
            profile_data = load_profile(output_path)
            if not profile_data:
                sys.exit(1)
            profiles.append(profile_data)
            startup = profile_data.get("startup_time_ms", 0)
            console.print(f"[green]{startup:.2f}ms[/green]")

    # Handle single vs multiple iterations
    if len(profiles) == 1:
        console.print("\n[dim]Single iteration - using profile directly[/dim]")
        averaged = profiles[0]
    else:
        # Discard first run (cache warmup), average the rest
        console.print(
            f"\n[dim]Discarding first run, averaging {len(profiles) - 1} runs...[/dim]"
        )
        averaged = average_profiles(profiles[1:])

    # Print summary
    print_profile_summary(averaged, "Averaged Profile")

    # Save profile
    timestamp = datetime.now().astimezone().strftime("%Y%m%d-%H%M%S")
    output_dir = args.output or CACHE_DIR

    output_dir.mkdir(parents=True, exist_ok=True)

    profile_path = output_dir / f"profile-{profile}-{timestamp}.json"
    with open(profile_path, "w") as f:
        json.dump(averaged, f, indent=2)
    console.print(f"\n[green]Profile saved:[/green] {profile_path}")

    # Handle baseline
    baseline_event = args.event if args.interactive else f"{args.event}-headless"
    baseline_file = get_baseline_file(baseline_event, profile)
    if args.baseline:
        with open(baseline_file, "w") as f:
            json.dump(averaged, f, indent=2)
        console.print(f"[green]Baseline saved:[/green] {baseline_file}")

    # Handle comparison
    if args.compare:
        if baseline_file.exists():
            baseline = load_profile(baseline_file)
            if baseline and baseline.get("endpoint") != averaged.get("endpoint"):
                console.print(
                    "[yellow]Baseline uses a different timing interval. "
                    "Run again with --baseline instead of --compare.[/yellow]"
                )
                return
            if baseline:
                diff = compare_profiles(baseline, averaged)
                if diff:
                    print_comparison(diff)

                    # Save diff
                    diff_path = output_dir / f"diff-{profile}-{timestamp}.json"
                    with open(diff_path, "w") as f:
                        json.dump(diff, f, indent=2)
                    console.print(f"[green]Diff saved:[/green] {diff_path}")
        else:
            console.print(
                "[yellow]No matching baseline found. "
                "Run again with --baseline instead of --compare.[/yellow]"
            )


if __name__ == "__main__":
    main()
