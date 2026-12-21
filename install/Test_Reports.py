"""ArcGIS Pro entry point for the four supported Reports smoke/diagnostics checks."""
from pathlib import Path
import sys


def main():
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from Test_Elevation_Reports import main as run_tests
    run_tests("reports")


if __name__ == "__main__":
    main()
