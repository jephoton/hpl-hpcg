import json
import tempfile
import unittest
from pathlib import Path

from src.hpl_hpcg.parser import (
    append_verified_run,
    main as parser_main,
    parse_fio_output,
    parse_gpu_output,
    parse_gromacs_output,
    parse_hpcg_output,
    parse_hpl_output,
)

SAMPLE_HPL_PASS = """
================================================================================
T/V                N    NB     P     Q               Time                 Gflops
--------------------------------------------------------------------------------
WR11C2R4       10000   128     2     2               3.42              1.949e+02
HPL_pdgesv() start time Mon Dec 28 23:59:00 2026

HPL_pdgesv() end time   Mon Dec 28 23:59:03 2026

--------------------------------------------------------------------------------
||Ax-b||_oo/(eps*(||A||_oo*||x||_oo+||b||_oo)*N)=   3.1415926e-03 ...... PASSED
================================================================================

Finished      1 tests with the following results:
              1 tests completed and passed residual checks,
              0 tests completed and failed residual checks,
              0 tests skipped because of illegal input values.
"""

SAMPLE_HPL_FAIL = """
================================================================================
T/V                N    NB     P     Q               Time                 Gflops
--------------------------------------------------------------------------------
WR11C2R4       10000   128     2     2               3.42              1.949e+02
--------------------------------------------------------------------------------
||Ax-b||_oo/(eps*(||A||_oo*||x||_oo+||b||_oo)*N)=   9.9999999e+02 ...... FAILED
================================================================================
"""

SAMPLE_HPCG_VALID = """
HPCG-Benchmark
version=3.1
Machine Summary=
Machine Summary::Distributed Processes=4
Machine Summary::Threads per processes=4
Global Problem Dimensions=
Global Problem Dimensions::Global nx=128
Global Problem Dimensions::Global ny=128
Global Problem Dimensions::Global nz=64
Final Summary=
Final Summary::HPCG result is VALID with a GFLOP/s rating of=12.4567
Final Summary::HPCG 2.4 rating for historical reasons is=12.9012
"""

SAMPLE_HPCG_INVALID = """
HPCG-Benchmark
version=3.1
Machine Summary::Distributed Processes=4
Machine Summary::Threads per processes=4
Final Summary::HPCG result is INVALID.
"""


class TestBenchmarkParser(unittest.TestCase):
    def test_parse_hpl_pass(self) -> None:
        result = parse_hpl_output(SAMPLE_HPL_PASS)
        self.assertEqual(result["benchmark"], "hpl")
        self.assertTrue(result["valid"])
        self.assertEqual(result["n"], 10000)
        self.assertEqual(result["nb"], 128)
        self.assertEqual(result["p"], 2)
        self.assertEqual(result["q"], 2)
        self.assertAlmostEqual(result["time_s"], 3.42, places=2)
        self.assertAlmostEqual(result["gflops"], 194.9, places=1)

    def test_parse_hpl_fail(self) -> None:
        result = parse_hpl_output(SAMPLE_HPL_FAIL)
        self.assertEqual(result["benchmark"], "hpl")
        self.assertFalse(result["valid"])
        self.assertAlmostEqual(result["gflops"], 194.9, places=1)

    def test_parse_hpl_empty_is_invalid(self) -> None:
        result = parse_hpl_output("no benchmark output here")
        self.assertFalse(result["valid"])
        self.assertIsNone(result["gflops"])

    def test_parse_hpcg_valid(self) -> None:
        result = parse_hpcg_output(SAMPLE_HPCG_VALID)
        self.assertEqual(result["benchmark"], "hpcg")
        self.assertTrue(result["valid"])
        self.assertAlmostEqual(result["gflops"], 12.4567, places=4)
        self.assertEqual(result["mpi_ranks"], 4)
        self.assertEqual(result["omp_threads"], 4)
        self.assertEqual(result["nx"], 128)
        self.assertEqual(result["ny"], 128)
        self.assertEqual(result["nz"], 64)

    def test_parse_hpcg_invalid(self) -> None:
        result = parse_hpcg_output(SAMPLE_HPCG_INVALID)
        self.assertEqual(result["benchmark"], "hpcg")
        self.assertFalse(result["valid"])
        self.assertIsNone(result["gflops"])

    def test_append_verified_run_only_writes_valid(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            log_path = Path(tmp) / "runs.jsonl"
            valid_rec = parse_hpl_output(SAMPLE_HPL_PASS)
            invalid_rec = parse_hpl_output(SAMPLE_HPL_FAIL)

            self.assertTrue(append_verified_run(valid_rec, log_path, label="baseline"))
            self.assertFalse(append_verified_run(invalid_rec, log_path, label="bad"))

            lines = log_path.read_text(encoding="utf-8").strip().splitlines()
            self.assertEqual(len(lines), 1)
            stored = json.loads(lines[0])
            self.assertEqual(stored["label"], "baseline")
            self.assertTrue(stored["valid"])
            self.assertIn("timestamp_utc", stored)

    def test_cli_records_provenance_fields(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            raw_file = tmp_path / "hpl.out"
            log_path = tmp_path / "runs.jsonl"
            raw_file.write_text(SAMPLE_HPL_PASS, encoding="utf-8")

            rc = parser_main(
                [
                    "--benchmark",
                    "hpl",
                    "--input",
                    str(raw_file),
                    "--log",
                    str(log_path),
                    "--label",
                    "tune-1",
                    "--mpi-ranks",
                    "4",
                    "--omp-threads",
                    "4",
                    "--git-sha",
                    "abc1234",
                    "--blas",
                    "openblas",
                    "--binding=--bind-to core",
                ]
            )
            self.assertEqual(rc, 0)
            stored = json.loads(log_path.read_text(encoding="utf-8").strip())
            self.assertEqual(stored["git_sha"], "abc1234")
            self.assertEqual(stored["blas"], "openblas")
            self.assertEqual(stored["binding"], "--bind-to core")

    def test_parse_gpu_valid_with_power(self) -> None:
        sample = json.dumps(
            {
                "valid": True,
                "vram_bw_gb_s": 420.5,
                "fp64_gflops": 450.2,
                "fp32_gflops": 28500.0,
                "fp16_gflops": 95000.0,
                "avg_power_w": 78.5,
                "power_limit_w": 80.0,
            }
        )
        rec = parse_gpu_output(sample)
        self.assertEqual(rec["benchmark"], "gpu")
        self.assertTrue(rec["valid"])
        self.assertAlmostEqual(rec["vram_bw_gb_s"], 420.5, places=1)
        self.assertAlmostEqual(rec["fp64_gflops"], 450.2, places=1)
        self.assertAlmostEqual(rec["fp32_gflops_per_w"], 28500.0 / 78.5, places=2)
        self.assertAlmostEqual(rec["fp16_gflops_per_w"], 95000.0 / 78.5, places=2)
        self.assertAlmostEqual(rec["fp64_gflops_per_w"], 450.2 / 78.5, places=2)

    def test_parse_gpu_invalid(self) -> None:
        sample = json.dumps({"valid": False, "vram_bw_gb_s": 0.0})
        rec = parse_gpu_output(sample)
        self.assertEqual(rec["benchmark"], "gpu")
        self.assertFalse(rec["valid"])

    def test_parse_fio_read_valid(self) -> None:
        sample = json.dumps(
            {
                "jobs": [
                    {
                        "jobname": "seq_read",
                        "error": 0,
                        "read": {
                            "bw_bytes": 2500_000_000,
                            "iops": 2384.19,
                            "clat_ns": {"percentile": {"95.000000": 4_200_000}},
                        },
                        "write": {"bw_bytes": 0, "iops": 0.0, "clat_ns": {}},
                    }
                ]
            }
        )
        rec = parse_fio_output(sample)
        self.assertEqual(rec["benchmark"], "fio")
        self.assertTrue(rec["valid"])
        self.assertEqual(rec["pattern"], "seq_read")
        self.assertAlmostEqual(rec["bw_mb_s"], 2500.0, places=1)
        self.assertAlmostEqual(rec["iops"], 2384.19, places=2)
        self.assertAlmostEqual(rec["lat_p95_ms"], 4.2, places=2)

    def test_parse_fio_write_valid(self) -> None:
        sample = json.dumps(
            {
                "jobs": [
                    {
                        "jobname": "rand_write_4k",
                        "error": 0,
                        "read": {"bw_bytes": 0, "iops": 0.0, "clat_ns": {}},
                        "write": {
                            "bw_bytes": 160_000_000,
                            "iops": 39062.5,
                            "clat_ns": {"percentile": {"95.000000": 1_500_000}},
                        },
                    }
                ]
            }
        )
        rec = parse_fio_output(sample)
        self.assertEqual(rec["benchmark"], "fio")
        self.assertTrue(rec["valid"])
        self.assertEqual(rec["pattern"], "rand_write_4k")
        self.assertAlmostEqual(rec["bw_mb_s"], 160.0, places=1)
        self.assertAlmostEqual(rec["iops"], 39062.5, places=1)
        self.assertAlmostEqual(rec["lat_p95_ms"], 1.5, places=2)

    def test_parse_fio_invalid(self) -> None:
        sample = json.dumps({"jobs": [{"jobname": "bad", "error": 1}]})
        rec = parse_fio_output(sample)
        self.assertEqual(rec["benchmark"], "fio")
        self.assertFalse(rec["valid"])

    def test_parse_gromacs_valid(self) -> None:
        sample = """
               Core t (s)   Wall t (s)        (%)
       Time:      120.450        7.528     1600.0
                 (ns/day)    (hour/ns)
Performance:      229.540        0.105
Finished mdrun on rank 0
"""
        rec = parse_gromacs_output(sample)
        self.assertEqual(rec["benchmark"], "gromacs")
        self.assertTrue(rec["valid"])
        self.assertAlmostEqual(rec["ns_per_day"], 229.540, places=3)
        self.assertAlmostEqual(rec["hours_per_ns"], 0.105, places=3)
        self.assertAlmostEqual(rec["wall_s"], 7.528, places=3)

    def test_parse_gromacs_invalid(self) -> None:
        rec = parse_gromacs_output("Fatal error: segmentation fault before finish")
        self.assertEqual(rec["benchmark"], "gromacs")
        self.assertFalse(rec["valid"])


if __name__ == "__main__":
    unittest.main()
