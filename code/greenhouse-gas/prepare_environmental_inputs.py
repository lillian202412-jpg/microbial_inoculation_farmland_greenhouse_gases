from pathlib import Path
import csv
import math

from openpyxl import load_workbook


import argparse

parser = argparse.ArgumentParser(description="Prepare aligned study, response and predictor records.")
parser.add_argument("workbook", type=Path)
parser.add_argument("output_csv", type=Path)
args = parser.parse_args()
SOURCE, OUTPUT = args.workbook, args.output_csv

ENVIRONMENTAL_FACTORS = [
    ("Elev", "海拔_GloElev_30as (m)"),
    ("Tavg", "平均气温_TerraClimate (°C)"),
    ("Prec", "累计降水量 (mm)"),
    ("VPD", "平均VPD (kPa)"),
    ("SWS", "平均土壤储水量 (mm)"),
    ("SR", "平均太阳辐射 (W/m²)"),
    ("PET", "累计PET (mm)"),
    ("P_PET", "试验期P/PET比"),
]
SPECS = {
    "CH4": ("RF_CH", "CH"),
    "CO2": ("RF_CO", "CO"),
    "N2O": ("RF_NO", "NO"),
}


def finite_number(value):
    return isinstance(value, (int, float)) and math.isfinite(float(value))


def main():
    workbook = load_workbook(SOURCE, data_only=True, read_only=True)
    source = workbook["Sheet2"]
    source_rows = list(source.iter_rows(values_only=True))
    source_headers = list(source_rows[0])
    source_index = {str(value): i for i, value in enumerate(source_headers)}
    gas_columns = [name for name in source_index if name.startswith("Detailed measurement indicators:")]
    if len(gas_columns) != 1:
        raise RuntimeError(f"Expected one gas-indicator column, found {gas_columns}")
    gas_indicator = gas_columns[0]

    output_rows = []
    for gas, (sheet_name, target) in SPECS.items():
        rf_rows = []
        for row in workbook[sheet_name].iter_rows(values_only=True):
            if rf_rows and row[0] is None:
                break
            rf_rows.append(row)
        rf_headers = list(rf_rows[0])
        rf_index = {str(value): i for i, value in enumerate(rf_headers)}

        matched_source = []
        for row in source_rows[1:]:
            if str(row[source_index[gas_indicator]]) != target:
                continue
            values = [row[source_index["G"]]] + [row[source_index[name]] for _, name in ENVIRONMENTAL_FACTORS]
            if all(finite_number(value) for value in values) and row[source_index["number"]] is not None:
                matched_source.append(row)

        if len(matched_source) != len(rf_rows) - 1:
            raise RuntimeError(f"{gas}: source rows {len(matched_source)} != RF rows {len(rf_rows)-1}")

        for rf_row, source_row in zip(rf_rows[1:], matched_source):
            rf_values = [rf_row[rf_index[target]]] + [rf_row[rf_index[name]] for _, name in ENVIRONMENTAL_FACTORS]
            source_values = [source_row[source_index["G"]]] + [source_row[source_index[name]] for _, name in ENVIRONMENTAL_FACTORS]
            if any(abs(float(a) - float(b)) > 1e-10 for a, b in zip(rf_values, source_values)):
                raise RuntimeError(f"{gas}: RF and source rows are not aligned")
            output_rows.append({
                "gas": gas,
                "study": str(source_row[source_index["number"]]),
                "response": float(rf_values[0]),
                **{short: float(source_row[source_index[full]]) for short, full in ENVIRONMENTAL_FACTORS},
            })

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.DictWriter(stream, fieldnames=["gas", "study", "response"] + [x[0] for x in ENVIRONMENTAL_FACTORS])
        writer.writeheader()
        writer.writerows(output_rows)
    print(OUTPUT.resolve(), len(output_rows))


if __name__ == "__main__":
    main()
