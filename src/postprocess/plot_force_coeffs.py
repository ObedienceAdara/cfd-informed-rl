from pathlib import Path
import sys

import numpy as np
import matplotlib.pyplot as plt


def main():
    case_dir = Path(
        sys.argv[1] if len(sys.argv) > 1 else "."
    ).resolve()

    data_file = (
        case_dir
        / "postProcessing"
        / "forceCoeffs1"
        / "0"
        / "forceCoeffs.dat"
    )

    output_dir = case_dir / "diagnostics"
    output_dir.mkdir(parents=True, exist_ok=True)

    if not data_file.exists():
        raise FileNotFoundError(data_file)

    data = np.loadtxt(data_file, comments="#")

    if data.ndim != 2 or data.shape[1] < 6:
        raise ValueError(
            f"Unexpected coefficient data shape: {data.shape}"
        )

    iteration = data[:, 0]

    coefficients = {
        "Cd": (2, "Drag coefficient", "Cd"),
        "Cl": (3, "Lift coefficient", "Cl"),
        "Cm": (1, "Pitching moment coefficient", "Cm"),
    }

    for name, (column, ylabel, filename) in coefficients.items():

        fig, ax = plt.subplots(figsize=(10, 5))

        ax.plot(iteration, data[:, column])

        ax.set_title(f"CFD-001: {ylabel}")
        ax.set_xlabel("Steady-state iteration index")
        ax.set_ylabel(ylabel)

        ax.grid(True, alpha=0.3)

        fig.tight_layout()

        output_file = output_dir / f"{filename}_history.png"

        fig.savefig(output_file, dpi=200)
        plt.close(fig)

        print(f"Saved: {output_file}")

    print("\nCoefficient block averages:")

    for start in range(0, len(data) - 1, 100):

        block = data[start:min(start + 100, len(data))]

        if len(block) < 100:
            continue

        print(
            f"{block[0, 0]:.0f}-{block[-1, 0]:.0f}: "
            f"Cd={np.mean(block[:, 2]):.6f}, "
            f"Cl={np.mean(block[:, 3]):.6f}, "
            f"Cm={np.mean(block[:, 1]):.6f}"
        )


if __name__ == "__main__":
    main()
