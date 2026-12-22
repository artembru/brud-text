"""Summarise a week of temperature readings."""

from dataclasses import dataclass
from statistics import mean

FREEZING = 0.0


@dataclass
class Reading:
    day: str
    celsius: float

    def is_freezing(self) -> bool:
        return self.celsius <= FREEZING


def summary(readings: list[Reading]) -> str:
    # An empty week has no average.
    if not readings:
        return "No readings"
    average = mean(reading.celsius for reading in readings)
    cold = sum(1 for reading in readings if reading.is_freezing())
    return f"Average {average:.1f} C, {cold} freezing day(s)"


if __name__ == "__main__":
    week = [
        Reading("Monday", 3.5),
        Reading("Tuesday", -1.2),
        Reading("Wednesday", 0.4),
        Reading("Thursday", 5.0),
    ]
    print(summary(week))
