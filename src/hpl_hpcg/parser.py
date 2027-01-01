"""Parsers and verified JSONL logger for HPL and HPCG benchmark outputs."""

from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

_HPL_ROW_RE = re.compile(
    r"^\s*(W[A-Z0-9]+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+([0-9.eE+-]+)\s+([0-9.eE+-]+)\s*$",
    re.MULTILINE,
)
_HPL_RESIDUAL_RE = re.compile(r"\.\.\.\.\.\.\s+(PASSED|FAILED)\b")

_HPCG_VALID_RE = re.compile(
    r"HPCG result is VALID with a GFLOP/s rating of=([0-9.eE+-]+)"
)
_HPCG_INT_FIELDS = {
    "mpi_ranks": re.compile(r"Machine Summary::Distributed Processes=(\d+)"),
    "omp_threads": re.compile(r"Machine Summary::Threads per processes=(\d+)"),
    "nx": re.compile(r"Global Problem Dimensions::Global nx=(\d+)"),
    "ny": re.compile(r"Global Problem Dimensions::Global ny=(\d+)"),
    "nz": re.compile(r"Global Problem Dimensions::Global nz=(\d+)"),
}

_GMX_PERF_RE = re.compile(r"Performance:\s+([0-9.]+)\s+([0-9.]+)")
_GMX_TIME_RE = re.compile(r"Time:\s+([0-9.]+)\s+([0-9.]+)\s+([0-9.]+)")


def parse_hpl_output(text: str) -> dict[str, Any]:
    """Parse Netlib HPL stdout into a structured record."""
    row_match = _HPL_ROW_RE.search(text)
    residual_match = _HPL_RESIDUAL_RE.search(text)

    if not row_match:
        return {
            "benchmark": "hpl",
            "valid": False,
            "gflops": None,
            "time_s": None,
            "n": None,
            "nb": None,
            "p": None,
            "q": None,
            "variant": None,
        }

    variant, n_str, nb_str, p_str, q_str, time_str, gflops_str = row_match.groups()
    passed = residual_match is not None and residual_match.group(1) == "PASSED"

    return {
        "benchmark": "hpl",
        "valid": passed,
        "gflops": float(gflops_str),
        "time_s": float(time_str),
        "n": int(n_str),
        "nb": int(nb_str),
        "p": int(p_str),
        "q": int(q_str),
        "variant": variant,
    }


def parse_hpcg_output(text: str) -> dict[str, Any]:
    """Parse an HPCG-Benchmark_*.txt summary file into a structured record."""
    valid_match = _HPCG_VALID_RE.search(text)
    record: dict[str, Any] = {
        "benchmark": "hpcg",
        "valid": valid_match is not None,
        "gflops": float(valid_match.group(1)) if valid_match else None,
    }

    for key, pattern in _HPCG_INT_FIELDS.items():
        match = pattern.search(text)
        record[key] = int(match.group(1)) if match else None

    return record


def parse_gpu_output(text: str) -> dict[str, Any]:
    """Parse native CUDA/cuBLAS benchmark JSON output into a structured record."""
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return {"benchmark": "gpu", "valid": False}

    valid = bool(data.get("valid"))
    record: dict[str, Any] = {
        "benchmark": "gpu",
        "valid": valid,
        "vram_bw_gb_s": data.get("vram_bw_gb_s"),
        "fp64_gflops": data.get("fp64_gflops"),
        "fp32_gflops": data.get("fp32_gflops"),
        "fp16_gflops": data.get("fp16_gflops"),
        "avg_power_w": data.get("avg_power_w"),
        "power_limit_w": data.get("power_limit_w"),
    }

    avg_w = record.get("avg_power_w")
    if valid and isinstance(avg_w, (int, float)) and avg_w > 0:
        for key in ("fp64", "fp32", "fp16"):
            gf = record.get(f"{key}_gflops")
            if isinstance(gf, (int, float)):
                record[f"{key}_gflops_per_w"] = round(gf / avg_w, 4)

    return record


def parse_fio_output(text: str) -> dict[str, Any]:
    """Parse FIO --output-format=json output for a single-job run."""
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return {"benchmark": "fio", "valid": False}

    jobs = data.get("jobs") or []
    if not jobs:
        return {"benchmark": "fio", "valid": False}

    job = jobs[0]
    if job.get("error", 1) != 0:
        return {"benchmark": "fio", "valid": False, "pattern": job.get("jobname")}

    read_stats = job.get("read") or {}
    write_stats = job.get("write") or {}
    read_bw = float(read_stats.get("bw_bytes", 0))
    write_bw = float(write_stats.get("bw_bytes", 0))

    if read_bw >= write_bw and read_bw > 0:
        active = read_stats
        direction = "read"
    elif write_bw > 0:
        active = write_stats
        direction = "write"
    else:
        return {"benchmark": "fio", "valid": False, "pattern": job.get("jobname")}

    p95_ns = (active.get("clat_ns") or {}).get("percentile", {}).get("95.000000")
    lat_p95_ms = round(float(p95_ns) / 1e6, 4) if p95_ns is not None else None

    return {
        "benchmark": "fio",
        "valid": True,
        "pattern": job.get("jobname"),
        "direction": direction,
        "bw_mb_s": round(float(active.get("bw_bytes", 0)) / 1e6, 2),
        "iops": round(float(active.get("iops", 0.0)), 2),
        "lat_p95_ms": lat_p95_ms,
    }


def parse_gromacs_output(text: str) -> dict[str, Any]:
    """Parse GROMACS mdrun log/stderr into a structured record."""
    perf_match = _GMX_PERF_RE.search(text)
    if not perf_match:
        return {"benchmark": "gromacs", "valid": False}

    time_match = _GMX_TIME_RE.search(text)
    return {
        "benchmark": "gromacs",
        "valid": True,
        "ns_per_day": float(perf_match.group(1)),
        "hours_per_ns": float(perf_match.group(2)),
        "wall_s": float(time_match.group(2)) if time_match else None,
    }


def append_verified_run(
    record: dict[str, Any],
    log_path: Path,
    *,
    label: str = "baseline",
    extra: dict[str, Any] | None = None,
) -> bool:
    """Append a verified run record to a JSONL file. Returns False if invalid."""
    if not record.get("valid"):
        return False

    entry = {
        "timestamp_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "label": label,
        **record,
    }
    if extra:
        entry.update({k: v for k, v in extra.items() if v is not None})

    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, sort_keys=True) + "\n")
    return True


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify HPL or HPCG output and log valid runs to JSONL."
    )
    parser.add_argument(
        "--benchmark", choices=("hpl", "hpcg", "gpu", "fio", "gromacs"), required=True
    )
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--log", type=Path, default=Path("results/runs.jsonl"))
    parser.add_argument("--label", default="baseline")
    parser.add_argument("--mpi-ranks", type=int, default=None)
    parser.add_argument("--omp-threads", type=int, default=None)
    parser.add_argument("--git-sha", default=None)
    parser.add_argument("--blas", default=None)
    parser.add_argument("--binding", default=None)
    args = parser.parse_args(argv)

    raw_text = args.input.read_text(encoding="utf-8", errors="replace")
    if args.benchmark == "hpl":
        record = parse_hpl_output(raw_text)
    elif args.benchmark == "hpcg":
        record = parse_hpcg_output(raw_text)
    elif args.benchmark == "gpu":
        record = parse_gpu_output(raw_text)
    elif args.benchmark == "fio":
        record = parse_fio_output(raw_text)
    else:
        record = parse_gromacs_output(raw_text)

    extra: dict[str, Any] = {}
    if args.mpi_ranks is not None and record.get("mpi_ranks") is None:
        extra["mpi_ranks"] = args.mpi_ranks
    if args.omp_threads is not None and record.get("omp_threads") is None:
        extra["omp_threads"] = args.omp_threads
    if args.git_sha:
        extra["git_sha"] = args.git_sha
    if args.blas:
        extra["blas"] = args.blas
    if args.binding:
        extra["binding"] = args.binding

    if not append_verified_run(record, args.log, label=args.label, extra=extra):
        print(
            f"[INVALID] {args.benchmark.upper()} run failed verification; not logged.",
            file=sys.stderr,
        )
        return 1

    if args.benchmark == "gpu":
        print(
            f"[VERIFIED] GPU FP64={record.get('fp64_gflops')} FP32={record.get('fp32_gflops')} "
            f"FP16={record.get('fp16_gflops')} GFLOP/s VRAM={record.get('vram_bw_gb_s')} GB/s "
            f"({record.get('avg_power_w')} W) -> {args.log}"
        )
    elif args.benchmark == "fio":
        print(
            f"[VERIFIED] FIO {record.get('pattern')} {record.get('bw_mb_s')} MB/s "
            f"({record.get('iops')} IOPS, p95={record.get('lat_p95_ms')} ms) -> {args.log}"
        )
    elif args.benchmark == "gromacs":
        print(
            f"[VERIFIED] GROMACS {record.get('ns_per_day')} ns/day "
            f"(wall={record.get('wall_s')} s) -> {args.log}"
        )
    else:
        print(
            f"[VERIFIED] {args.benchmark.upper()} {record['gflops']:.4f} GFLOP/s -> {args.log}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
