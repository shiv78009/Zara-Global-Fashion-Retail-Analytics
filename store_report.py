"""
store_report.py : weekly store report for Zara (Capstone Part 4, Option 2)

What it does
1. reads the cleaned sales data and builds the weekly store summary
   (store, week, net sales, same week last year, return rate)
2. writes store_alerts.csv      : the stores that crossed a threshold
3. writes store_report.txt      : totals for each country + a ready-to-paste prompt for an LLM
4. saves weekly_sales_by_country.png

Libraries: pandas, numpy, matplotlib and python's built-in modules only.

How to run
    python store_report.py                      (uses the WEEK written below)
    python store_report.py --week 2025-03-10    (report for another week)
    python store_report.py --scan               (shows the weeks that have the most alerts)
"""
import argparse
from pathlib import Path

import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# ------------------------------------------------------------------ settings
WEEK = "2025-03-10"        # Monday of the week to report on (change this line to report on another week)
DATA_DIR = Path(r"C:\Users\DELL\Desktop\zara_data\output")     # folder with the files exported by the EDA notebook
SALES_DROP = 0.10          # alert when net sales fell by more than 10% against the same week last year
RETURN_LIMIT = 0.07        # alert when the return rate is above 7%
# --------------------------------------------------------------------------


def build_weekly_from_sales(path):
    """Build the weekly store summary from the big cleaned sales file (read in chunks)."""
    parts = []
    use = ["Store ID", "Country", "Date", "Transaction Type", "Quantity", "net_usd"]
    for ch in pd.read_csv(path, usecols=use, parse_dates=["Date"], chunksize=1_000_000):
        ch["week"] = ch["Date"].dt.to_period("W-SUN").dt.start_time
        sale = ch["Transaction Type"] == "Sale"
        ch["sold"] = np.where(sale, ch["Quantity"], 0)
        ch["returned"] = np.where(~sale, ch["Quantity"].abs(), 0)
        parts.append(ch.groupby(["Store ID", "Country", "week"])[["net_usd", "sold", "returned"]].sum().reset_index())
    w = pd.concat(parts).groupby(["Store ID", "Country", "week"], as_index=False).sum()
    w = w.rename(columns={"net_usd": "net_sales"})
    w["return_rate"] = w["returned"] / w["sold"].replace(0, np.nan)
    last_year = w[["Store ID", "week", "net_sales"]].copy()
    last_year["week"] = last_year["week"] + pd.Timedelta(weeks=52)
    w = w.merge(last_year.rename(columns={"net_sales": "same_week_last_year"}), on=["Store ID", "week"], how="left")
    w["City"] = "Store " + w["Store ID"].astype(str)
    return w


def load_weekly(data_dir):
    """Use the cleaned sales file if it is there, otherwise the weekly summary exported by the notebook."""
    sales_file = data_dir / "sales_clean.csv"
    weekly_file = data_dir / "weekly_store_summary.csv"
    if sales_file.exists():
        print("reading", sales_file.name, "(this can take a few minutes)")
        w = build_weekly_from_sales(sales_file)
    elif weekly_file.exists():
        print("reading", weekly_file.name)
        w = pd.read_csv(weekly_file, parse_dates=["week"])
    else:
        raise SystemExit(f"Cannot find sales_clean.csv or weekly_store_summary.csv in {data_dir}")
    w["change"] = w["net_sales"] / w["same_week_last_year"] - 1
    w["alert_sales"] = w["change"] < -SALES_DROP
    w["alert_returns"] = w["return_rate"] > RETURN_LIMIT
    w["alert"] = w["alert_sales"] | w["alert_returns"]
    w["store"] = w["City"].astype(str) + " (" + w["Country"].astype(str) + ")"
    return w


def scan(w):
    """Which weeks have the most alerts? Helps to pick a week to report on."""
    s = w[w["same_week_last_year"].notna()].groupby("week").agg(alerts=("alert", "sum"), stores=("alert", "size"))
    s = s[s["stores"] >= 30].sort_values(["alerts", "stores"], ascending=False).head(10)
    print("Weeks with the most alerts (week starts on a Monday):")
    print(s.to_string())


def make_prompt(week, flagged):
    """Prompt for the LLM, same style as my best prompt in Task A (role + context + examples + fixed format)."""
    lines = [
        "You are a store performance analyst at Zara. Every Monday you write short notes for store managers.",
        "Definitions: net sales = sales minus refunds in USD; change = net sales against the same week last year; "
        "return rate = units returned divided by units sold. A store is flagged when net sales fell by more than "
        f"{SALES_DROP:.0%} or the return rate is above {RETURN_LIMIT:.0%}.",
        "",
        f"Flagged stores for the week starting {week:%d %b %Y}:",
        "Store | Net sales (USD) | Same week last year (USD) | Change | Return rate",
    ]
    for r in flagged.itertuples():
        ly = "no data" if pd.isna(r.same_week_last_year) else f"{r.same_week_last_year:,.0f}"
        ch = "n/a" if pd.isna(r.change) else f"{r.change:+.1%}"
        rr = "n/a" if pd.isna(r.return_rate) else f"{r.return_rate:.1%}"
        lines.append(f"{r.store} | {r.net_sales:,.0f} | {ly} | {ch} | {rr}")
    lines += [
        "",
        "Task: write one note of at most 60 words for each flagged store manager. Use only the numbers in the table. "
        "If you do not know the cause, write 'check on site' instead of guessing.",
        "Format for each store: Store | What happened (with the numbers) | One thing to check | One action for this week.",
        "",
        "Example 1:",
        "Input: Store A (Spain) | 80,000 | 100,000 | -20.0% | 5.0%",
        "Output: Store A (Spain) | Net sales fell 20.0% (80,000 against 100,000 a year ago); returns are normal at 5.0%. "
        "| Staffing and opening hours in the evening, the busiest time. | Review the shift plan for this week and report on Friday.",
        "Example 2:",
        "Input: Store B (France) | 120,000 | 110,000 | +9.1% | 8.4%",
        "Output: Store B (France) | Sales are up 9.1% but the return rate is high at 8.4%. "
        "| Check on site which products come back and why. | Count the returns for 3 days and send the top 5 products.",
    ]
    return "\n".join(lines)


def make_chart(w, week, out_file):
    c = w.groupby(["week", "Country"])["net_sales"].sum().unstack() / 1e6
    c = c[c.index < c.index.max()]                       # the last week of the data is not complete
    ax = c.plot(figsize=(11, 5), linewidth=1.8, colormap="Greys_r")
    ax.axvline(week, color="#A3262A", linestyle="--", linewidth=1.5)
    ax.text(week, ax.get_ylim()[1] * 0.97, "  report week", color="#A3262A", fontsize=9, va="top")
    ax.set(title="Weekly net sales by country", xlabel="week", ylabel="net sales (million USD)")
    ax.grid(alpha=0.3)
    plt.tight_layout()
    plt.savefig(out_file, dpi=140)
    plt.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--week", default=WEEK, help="Monday of the week, for example 2025-03-10")
    p.add_argument("--data-dir", default=str(DATA_DIR))
    p.add_argument("--scan", action="store_true", help="show the weeks with the most alerts")
    a = p.parse_args()

    data_dir = Path(a.data_dir)
    w = load_weekly(data_dir)
    if a.scan:
        scan(w)
        return

    week = pd.Timestamp(a.week)
    if week.dayofweek != 0:
        print(f"Note: {week:%Y-%m-%d} is not a Monday; using the Monday of that week.")
        week = week - pd.Timedelta(days=week.dayofweek)
    this_week = w[w["week"] == week]
    if this_week.empty:
        raise SystemExit(f"No data for the week starting {week:%Y-%m-%d}. Run with --scan to see possible weeks.")

    out_dir = data_dir / "report"
    out_dir.mkdir(exist_ok=True)

    # 1) the stores that crossed a threshold
    flagged = this_week[this_week["alert"]].sort_values("change")
    cols = ["Store ID", "store", "net_sales", "same_week_last_year", "change", "return_rate", "alert_sales", "alert_returns"]
    flagged[cols].to_csv(out_dir / "store_alerts.csv", index=False)

    # 2) totals for each country + the prompt
    by_country = this_week.groupby("Country").agg(stores=("Store ID", "nunique"), net_sales=("net_sales", "sum"),
                                                  same_week_last_year=("same_week_last_year", "sum"),
                                                  avg_return_rate=("return_rate", "mean"), alerts=("alert", "sum"))
    by_country["change"] = by_country["net_sales"] / by_country["same_week_last_year"] - 1
    text = [f"WEEKLY STORE REPORT, week starting {week:%d %b %Y}",
            f"Thresholds: net sales down more than {SALES_DROP:.0%} against the same week last year, or return rate above {RETURN_LIMIT:.0%}",
            f"Stores in the report: {this_week['Store ID'].nunique()} | stores flagged: {len(flagged)}", "",
            "TOTALS BY COUNTRY (USD)", by_country.round(3).to_string(), ""]
    if flagged.empty:
        text += ["No store crossed the thresholds this week, so there is nothing to send to the LLM.",
                 "Run  python store_report.py --scan  to find a week that has alerts."]
    else:
        text += ["COPY EVERYTHING BELOW THIS LINE INTO THE LLM", "-" * 60, make_prompt(week, flagged)]
    (out_dir / "store_report.txt").write_text("\n".join(text), encoding="utf-8")

    # 3) chart
    make_chart(w, week, out_dir / "weekly_sales_by_country.png")

    print(f"week {week:%Y-%m-%d}: {len(flagged)} stores flagged out of {this_week['Store ID'].nunique()}")
    print("files saved in", out_dir)
    for f in ["store_alerts.csv", "store_report.txt", "weekly_sales_by_country.png"]:
        print("  ", f)


if __name__ == "__main__":
    main()
